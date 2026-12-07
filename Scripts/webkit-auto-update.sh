#!/usr/bin/env bash
# Automated WebKit engine update, build, test, and release (roadmap 0115, ADR-0127).
#
# Runs on the maintainer's Mac, with the warm WebKit build tree ($SUNSET_WEBKIT, ~40 GB), the index's signing key and a git and
# gh that sign and publish as the maintainer:
#   1. Checks whether an update is due:
#        --mode=daily   runs only if `Scripts/webkit.sh behind` reports a security advisory newer than Engine/WebKit/base
#        --mode=weekly  runs unconditionally (default)
#        --mode=force   runs unconditionally (alias for weekly)
#        --dry-run      runs `webkit.sh behind` + `webkit.sh check` only; makes no commits, tags, or releases
#   2. Verifies the Sunset working tree is clean on `main` and level with `origin/main` (refuses to clobber active work).
#   3. Runs `Scripts/webkit.sh update [COMMIT]`: fetches WebKit main, applies patches (dropping any upstreamed), builds
#      Release WebKit, runs TestWebKitAPI + layout tests against Engine/WebKit/known-failures, moves Engine/WebKit/base
#      and re-exports patches only if everything passes.
#   4. Commits the updated Engine/WebKit/base + patches + release notes (auto-incrementing the next alpha/patch tag),
#      pushes them signed, creates and pushes the signed tag.
#   5. Builds and notarizes both variants (native + WebKit), builds both SSDLTA2 `.deltas` archives, signs
#      `release-index.json` + `.sig`, verifies SHA-256 + Ed25519 signature, and publishes the GitHub release.
#   6. On failure at any step: leaves `main` untouched (if before push) and records a diagnostic report in a GitHub issue.
#
#   Scripts/webkit-auto-update.sh [--mode=daily|weekly|force] [--dry-run] [--commit=SHA] [--no-release]
set -euo pipefail
cd "$(dirname "$0")/.."
repo="$PWD"

mode="weekly"
dry_run=0
commit=""
do_release=1

for arg in "$@"; do
    case "$arg" in
        --mode=*) mode="${arg#--mode=}" ;;
        --dry-run) dry_run=1 ;;
        --commit=*) commit="${arg#--commit=}" ;;
        --no-release) do_release=0 ;;
        -h|--help) sed -n '2,23p' "$0"; exit 0 ;;
        *) echo "webkit-auto-update: unknown argument: $arg" >&2; exit 2 ;;
    esac
done

case "$mode" in
    daily|weekly|force) ;;
    *) echo "webkit-auto-update: invalid --mode=$mode (use daily, weekly, or force)" >&2; exit 2 ;;
esac

# Single-instance lock so overlapping launchd triggers never race on the WebKit build tree.
lock_dir="${TMPDIR:-/tmp}/sunset-webkit-auto-update.lock"
if ! mkdir "$lock_dir" 2>/dev/null; then
    echo "webkit-auto-update: another run holds $lock_dir; exiting" >&2
    exit 0
fi
trap 'rm -rf "$lock_dir"' EXIT

log_dir="${SUNSET_WEBKIT_LOG_DIR:-$HOME/Library/Logs/Sunset}"
mkdir -p "$log_dir"
run_log="$log_dir/webkit-auto-update-$(date +%Y%m%d-%H%M%S).log"

log() {
    printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" | tee -a "$run_log"
}

report_failure() {
    local stage="$1" detail="$2"
    log "FAILED at stage=$stage: $detail"
    local title="Automated WebKit update failed ($stage)"
    local body
    # shellcheck disable=SC2016 # literal Markdown code fences
    body="$(printf 'Automated WebKit update failed at **%s** on %s.\n\n```\n%s\n```\n' "$stage" "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "$detail")"
    # Best-effort GitHub issue.
    gh issue create --repo g-cqd/Sunset --title "$title" --body "$body" >> "$run_log" 2>&1 || true
}

# Compute the next tag from the latest v* tag:
#   v0.1.0-alpha.15 -> v0.1.0-alpha.16
#   v0.1.0          -> v0.1.1
next_tag() {
    local latest="$1"
    if [[ "$latest" =~ ^(.*[^0-9])([0-9]+)$ ]]; then
        printf '%s%d\n' "${BASH_REMATCH[1]}" "$((BASH_REMATCH[2] + 1))"
    else
        echo "webkit-auto-update: cannot increment tag '$latest'" >&2
        return 1
    fi
}

log "starting (mode=$mode dry_run=$dry_run commit=${commit:-main} release=$do_release)"

# Step 1: check advisories (always logged; gates --mode=daily).
advisory_due=0
behind_out=""
set +e
behind_out="$(Scripts/webkit.sh behind 2>&1)"
behind_code=$?
set -e
log "behind (exit $behind_code): $behind_out"
if [ "$behind_code" -eq 1 ]; then
    advisory_due=1
elif [ "$behind_code" -ne 0 ]; then
    log "advisory check errored (exit $behind_code); continuing only if weekly/force"
fi

if [ "$mode" = "daily" ] && [ "$advisory_due" -eq 0 ]; then
    log "daily mode and no newer WebKit security advisory; nothing to do."
    exit 0
fi

if [ "$dry_run" -eq 1 ]; then
    log "dry-run: checking patch series against ${commit:-WebKit main}"
    if [ -n "$commit" ]; then
        Scripts/webkit.sh check "$commit" 2>&1 | tee -a "$run_log"
    else
        Scripts/webkit.sh check 2>&1 | tee -a "$run_log"
    fi
    log "dry-run complete."
    exit 0
fi

# Step 2: safety guards on the local Sunset repo before touching anything.
branch="$(git rev-parse --abbrev-ref HEAD)"
if [ "$branch" != "main" ]; then
    log "refusing to run: repo is on branch '$branch', not 'main'"
    exit 0
fi
if [ -n "$(git status --porcelain)" ]; then
    log "refusing to run: working tree has uncommitted changes"
    exit 0
fi
git fetch -q origin main --tags
behind_main="$(git rev-list --count HEAD..origin/main)"
ahead_main="$(git rev-list --count origin/main..HEAD)"
if [ "$ahead_main" -ne 0 ]; then
    log "refusing to run: local main is $ahead_main commit(s) ahead of origin/main"
    exit 0
fi
if [ "$behind_main" -ne 0 ]; then
    log "fast-forwarding local main ($behind_main commit(s))"
    git merge -q --ff-only origin/main
fi

# Check that this Mac can sign and publish before investing ~1h in a WebKit build.
if [ ! -f "$HOME/.config/sunset-signing/release-index-main.pem" ] || ! gh auth status > /dev/null 2>&1; then
    report_failure "preflight" "missing ~/.config/sunset-signing/release-index-main.pem, or gh is not signed in"
    exit 1
fi

old_base="$(cat Engine/WebKit/base)"
old_patches="$(find Engine/WebKit/patches -name '*.patch' | wc -l | tr -d ' ')"

# Step 3: run Scripts/webkit.sh update (fetch, apply, build, test, move base & export patches).
update_out="$(mktemp)"
set +e
if [ -n "$commit" ]; then
    Scripts/webkit.sh update "$commit" > "$update_out" 2>&1
else
    Scripts/webkit.sh update > "$update_out" 2>&1
fi
update_code=$?
set -e
cat "$update_out" >> "$run_log"
if [ "$update_code" -ne 0 ]; then
    tail_err="$(tail -40 "$update_out")"
    rm -f "$update_out"
    report_failure "webkit-update" "$tail_err"
    exit 1
fi
update_summary="$(cat "$update_out")"
rm -f "$update_out"

new_base="$(cat Engine/WebKit/base)"
new_patches="$(find Engine/WebKit/patches -name '*.patch' | wc -l | tr -d ' ')"
if [ "$new_base" = "$old_base" ] && [ -z "$(git status --porcelain Engine/WebKit)" ]; then
    log "WebKit is already at $new_base with no patch changes; nothing to release."
    exit 0
fi
log "WebKit updated: ${old_base:0:10} ($old_patches patches) -> ${new_base:0:10} ($new_patches patches)"

# Step 4: commit engine update, generate release notes, push signed commits, and tag.
short_new="${new_base:0:10}"
short_old="${old_base:0:10}"
reason="scheduled weekly update"
[ "$advisory_due" -eq 0 ] || reason="security advisory ($behind_out)"

git add Engine/WebKit/base Engine/WebKit/patches
git commit -q -m "WebKit: update base to $short_new ($new_patches patches; $reason)"

latest_tag="$(git tag --list 'v*' --sort=-v:refname | head -1)"
tag="$(next_tag "$latest_tag")"

if [ "$do_release" -eq 1 ]; then
    notes_file="docs/releases/$tag.md"
    cat > "$notes_file" <<EOF
WebKit engine update ($reason).

- WebKit \`$short_old\` ($old_patches patches) → \`$short_new\` ($new_patches patches); WebKit's test suites passed.
EOF
    git add "$notes_file"
    git commit -q -m "Release notes for $tag"
fi

if ! git push -q origin main >> "$run_log" 2>&1; then
    report_failure "push" "git push failed; see local log $run_log"
    exit 1
fi

if [ "$do_release" -eq 0 ]; then
    log "done (--no-release); pushed WebKit base $short_new to main."
    exit 0
fi

# The signed tag.
build="$(git rev-list --count HEAD)"
git tag -s "$tag" -m "Sunset ${tag#v} (build $build)"
git push -q origin "$tag" >> "$run_log" 2>&1

# Step 5: package both variants (native + WebKit), notarize, build SSDLTA2 deltas, sign the index, publish release.
dist="$repo/.build/dist-auto"
rm -rf "$dist" "$dist.build" "$repo/.build/app-package" "$repo/.build/app-webkit-release"
if ! Scripts/package-release.sh "$tag" "$dist" >> "$run_log" 2>&1; then
    report_failure "package-native" "Scripts/package-release.sh $tag failed (see $run_log)"
    exit 1
fi

notes_tmp="$(mktemp)"
Scripts/release-notes.sh "$tag" "$build" > "$notes_tmp"
if ! Scripts/package-variants.sh "$tag" "$dist" "$notes_tmp" >> "$run_log" 2>&1; then
    rm -f "$notes_tmp"
    report_failure "package-variants" "Scripts/package-variants.sh $tag failed (see $run_log)"
    exit 1
fi

# Publish the GitHub release. Release.yml may have published the native variant first: then this run's assets (both
# variants, one index) replace its.
prerelease_flag=()
case "$tag" in *-*) prerelease_flag=(--prerelease) ;; esac
title="Sunset ${tag#v} (build $build)"
if gh release view "$tag" --repo g-cqd/Sunset > /dev/null 2>&1; then
    publish() {
        gh release upload "$tag" "$dist"/* --clobber --repo g-cqd/Sunset &&
            gh release edit "$tag" --repo g-cqd/Sunset --title "$title" --notes-file "$notes_tmp" "${prerelease_flag[@]}"
    }
else
    publish() {
        gh release create "$tag" "$dist"/* --repo g-cqd/Sunset --title "$title" --notes-file "$notes_tmp" --verify-tag "${prerelease_flag[@]}"
    }
fi
if ! publish >> "$run_log" 2>&1; then
    rm -f "$notes_tmp"
    report_failure "publish-release" "gh release create $tag failed (see $run_log)"
    exit 1
fi
rm -f "$notes_tmp"

rm -rf "$dist" "$dist.build" "$repo/.build/app-package" "$repo/.build/app-webkit-release"
log "published $tag (build $build) with WebKit $short_new ($new_patches patches); summary: $update_summary"

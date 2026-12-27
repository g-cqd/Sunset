#!/usr/bin/env bash
# Packages, signs, notarizes, verifies, and zips the custom-WebKit variant in GitHub Actions (ADR-0125)
# by reusing the prebuilt custom WebKit frameworks from the latest published `Sunset-WebKit-*` release
# whose `SunsetWebKitBase` matches `Engine/WebKit/base`.
#
#   Scripts/ci-package-webkit.sh TAG DIST_DIR
#
# Expects `.build/app-package/Sunset.app` to exist from `Scripts/package-release.sh`, and `GH_TOKEN`
# (or public GitHub API access) to download the matching `Sunset-WebKit` frameworks archive.
set -euo pipefail
cd "$(dirname "$0")/.."

tag="${1:?usage: Scripts/ci-package-webkit.sh TAG DIST_DIR}"
dist="$(cd "${2:?usage: Scripts/ci-package-webkit.sh TAG DIST_DIR}" && pwd)"
native=".build/app-package/Sunset.app"
[ -x "$native/Contents/MacOS/Sunset" ] || { echo "ci-package-webkit: missing $native" >&2; exit 1; }

base="$(cat Engine/WebKit/base)"
build="$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$native/Contents/Info.plist")"
repo="${GITHUB_REPOSITORY:-g-cqd/Sunset}"

auth_header=()
if [ -n "${GH_TOKEN:-}" ]; then
    auth_header=(-H "Authorization: Bearer $GH_TOKEN")
fi

# Find the newest published Sunset-WebKit zip whose tag/asset is available on GitHub Releases.
url="$(
    curl -fsSL "${auth_header[@]}" "https://api.github.com/repos/$repo/releases?per_page=40" |
        /usr/bin/python3 -c '
import json, sys
found = []
for release in json.load(sys.stdin):
    if release.get("draft"): continue
    for asset in release.get("assets", []):
        name = asset["name"]
        if name.startswith("Sunset-WebKit-v") and name.endswith("-macos-arm64.zip") and "-build" in name:
            b = int(name.split("-build")[1].split("-")[0])
            found.append((b, asset["browser_download_url"]))
if found:
    found.sort(reverse=True)
    print(found[0][1])
'
)"

if [ -z "$url" ]; then
    echo "::warning::ci-package-webkit: no prior Sunset-WebKit release asset found; skipping WebKit variant"
    exit 0
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
echo "ci-package-webkit: downloading base WebKit frameworks from $url"
curl -fsSL -o "$work/webkit-source.zip" "$url"
ditto -x -k "$work/webkit-source.zip" "$work/extracted"
source_app="$(find "$work/extracted" -maxdepth 1 -name '*.app' | head -1)"
[ -d "$source_app/Contents/Frameworks/WebKit.framework" ] || {
    echo "::warning::ci-package-webkit: extracted archive lacks WebKit.framework; skipping"
    exit 0
}

buddy=/usr/libexec/PlistBuddy
found_base="$($buddy -c "Print :SunsetWebKitBase" "$source_app/Contents/Info.plist" 2>/dev/null || true)"
if [ "$found_base" != "$base" ]; then
    echo "::warning::ci-package-webkit: latest published WebKit base ($found_base) != Engine/WebKit/base ($base); skipping until WebKit is rebuilt"
    exit 0
fi

SUNSET_WEBKIT_PRODUCTS="$source_app/Contents/Frameworks" \
    Scripts/make-webkit-app.sh "$native" .build/app-webkit-release

webkit_app=".build/app-webkit-release/Sunset.app"
if [ "${SUNSET_SKIP_NOTARY:-0}" != "1" ]; then
    Scripts/notarize-app.sh "$webkit_app"
    spctl --assess --type execute --verbose=2 "$webkit_app"
fi

Scripts/smoke-launch.sh "$webkit_app" | tee "$work/smoke.txt"
grep -q "alive after 10 s" "$work/smoke.txt"

webkit_zip="$dist/Sunset-WebKit-$tag-build$build-macos-arm64.zip"
rm -f "$webkit_zip" "$webkit_zip.sha256"
(cd .build/app-webkit-release && ditto -c -k --keepParent Sunset.app "$webkit_zip")
(cd "$dist" && shasum -a 256 "$(basename "$webkit_zip")" > "$(basename "$webkit_zip").sha256")
echo "ci-package-webkit: packaged $webkit_zip"

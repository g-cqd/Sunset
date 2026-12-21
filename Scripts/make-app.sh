#!/usr/bin/env bash
# Builds Sunset.app with XcodeGen and xcodebuild from project.yml: no bundle assembled by hand.
#
#   Scripts/make-app.sh [debug|release] [output folder]     (default: debug, .build/app)
#
# The build number is the count of commits (CFBundleVersion must be numbers, and it grows); SUNSET_VERSION, when set, is the
# version people see (CFBundleShortVersionString, as 0.1.0), else project.yml's. Prints where the app is. Signing: Signing.xcconfig (ad hoc), overridden by Signing.local.xcconfig (see there).
set -euo pipefail

configuration="${1:-debug}"
output="${2:-.build/app}"
cd "$(dirname "$0")/.."

case "$configuration" in
    release) scheme_configuration=Release ;;
    *) scheme_configuration=Debug ;;
esac
build="$(git rev-list --count HEAD 2>/dev/null || echo 0)"
# A test of updates needs two builds of one commit: $SUNSET_BUILD_NUMBER gives this one's.
build="${SUNSET_BUILD_NUMBER:-$build}"
marketing=()
[ -z "${SUNSET_VERSION:-}" ] || marketing=(MARKETING_VERSION="$SUNSET_VERSION")

xcodegen generate --quiet
# The packages' build plug-in (AemiSDR's Metal shaders) and macros (InternedStrings) are ours: Xcode would ask to trust them in
# its window, which a command line build cannot answer.
log="$(mktemp)"
# SUNSET_DERIVED: another build directory (a clean build, to see every warning: an incremental one shows only those of the
# files it compiles again).
derived="${SUNSET_DERIVED:-.build/xcode}"
if ! xcodebuild -project Sunset.xcodeproj -scheme Sunset -configuration "$scheme_configuration" \
    -derivedDataPath "$derived" -skipPackagePluginValidation -skipMacroValidation \
    CURRENT_PROJECT_VERSION="$build" "${marketing[@]}" build >"$log" 2>&1; then
    grep -E "error:|BUILD FAILED" "$log" >&2 || tail -20 "$log" >&2
    exit 1
fi
# No warning ships: Swift 6's isolation diagnostics about Apple's frameworks stay warnings under -warnings-as-errors (until
# Swift 7), so the log is read. Those of the packages Sunset depends on (their checkouts) are theirs, listed, not failed.
ours="$(grep -E "^$PWD/(Sources|Tests)/[^:]+:[0-9]+:[0-9]+: warning:" "$log" | sort -u || true)"
theirs="$({ grep -E ": warning:" "$log" || true; } | { grep -v -E "^$PWD/(Sources|Tests)/" || true; } | sort -u | wc -l | tr -d ' ')"
[ "$theirs" = 0 ] || echo "make-app: $theirs warnings outside Sunset's sources (dependencies, the toolchain); see $log" >&2
if [ -n "$ours" ]; then
    printf 'make-app: warnings in Sunset'"'"'s sources:\n%s\n' "$ours" >&2
    exit 1
fi
built="$derived/Build/Products/$scheme_configuration/Sunset.app"
actual_build="$(plutil -extract CFBundleVersion raw "$built/Contents/Info.plist" 2>/dev/null || true)"
if [ "$actual_build" != "$build" ]; then
    echo "make-app: expected CFBundleVersion $build but $built has '${actual_build:-missing}' (stale bundle or wrong scheme)" >&2
    exit 1
fi
# The signature must hold what the app holds: an incremental build was seen running the phase that removes the iOS shader
# libraries after signing (2026-11-23, alpha.11: notarisation refused "the signature of the binary is invalid").
if ! codesign --verify --deep --strict "$built" 2>/dev/null; then
    echo "make-app: the built app's signature does not match its contents (an incremental build's order); building again in a fresh folder" >&2
    rm -rf "$derived"
    xcodebuild -project Sunset.xcodeproj -scheme Sunset -configuration "$scheme_configuration" \
        -derivedDataPath "$derived" -skipPackagePluginValidation -skipMacroValidation \
        CURRENT_PROJECT_VERSION="$build" "${marketing[@]}" build >"$log" 2>&1 || { tail -20 "$log" >&2; exit 1; }
    codesign --verify --deep --strict "$built" || { echo "make-app: the signature is still broken" >&2; exit 1; }
fi
# The loader's framework path is the executable's own (roadmap 0113, CRIT-02): Sunset WebKit runs on the WebKit in its
# Frameworks with no exception for the environment's loader variables, which stay ignored; the native build has none there.
otool_out="$(otool -l "$built/Contents/MacOS/Sunset")"
printf '%s\n' "$otool_out" | grep -q "DYLD_FRAMEWORK_PATH=@executable_path/../Frameworks" ||
    { echo "make-app: Sunset's executable does not set its framework path (LC_DYLD_ENVIRONMENT)" >&2; exit 1; }
mkdir -p "$output"
rm -rf "$output/Sunset.app"
ditto "$built" "$output/Sunset.app"

# Optional native ExtensionKit .appex embedding (colon-separated paths in SUNSET_EMBED_EXTENSIONS):
# copies each .appex into Sunset.app/Contents/Extensions and re-signs the outer bundle with the same identity.
if [ -n "${SUNSET_EMBED_EXTENSIONS:-}" ]; then
    sign_identity="$(codesign -dvv "$output/Sunset.app" 2>&1 | sed -n 's/^Authority=//p' | sed -n 1p || true)"
    mkdir -p "$output/Sunset.app/Contents/Extensions"
    IFS=':' read -r -a ext_paths <<< "$SUNSET_EMBED_EXTENSIONS"
    for ext_path in "${ext_paths[@]}"; do
        [ -z "$ext_path" ] && continue
        [ -d "$ext_path" ] || { echo "make-app: extension bundle not found: $ext_path" >&2; exit 1; }
        ext_name="$(basename "$ext_path")"
        rm -rf "$output/Sunset.app/Contents/Extensions/$ext_name"
        ditto "$ext_path" "$output/Sunset.app/Contents/Extensions/$ext_name"
        if [ -n "$sign_identity" ]; then
            codesign --force --sign "$sign_identity" --options runtime --timestamp "$output/Sunset.app/Contents/Extensions/$ext_name"
        else
            codesign --force --sign - --timestamp=none "$output/Sunset.app/Contents/Extensions/$ext_name"
        fi
    done
    if [ -n "$sign_identity" ]; then
        codesign --force --sign "$sign_identity" --options runtime --entitlements App/Sunset.entitlements --timestamp "$output/Sunset.app"
    else
        codesign --force --sign - --entitlements App/Sunset.entitlements --timestamp=none "$output/Sunset.app"
    fi
    codesign --verify --deep --strict "$output/Sunset.app" || { echo "make-app: embedded extension re-sign failed" >&2; exit 1; }
fi
# A build is not the Mac's browser: macOS sent a link from another app to a copy in .build once (2026-11-20, a test copy
# then ran with the person's settings). Only the installed app stays known to Launch Services.
lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
case "$output" in
    */Applications | */Applications/) ;;
    *) "$lsregister" -u "$built" "$output/Sunset.app" 2>/dev/null || true ;;
esac
details="$(codesign -dvv "$output/Sunset.app" 2>&1 || true)"
signed="$(printf '%s\n' "$details" | sed -n 's/^Authority=//p' | sed -n 1p)"
echo "signed: ${signed:-ad hoc (macOS will ask for its permissions again)}" >&2
echo "$output/Sunset.app"

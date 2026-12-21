#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

# Use a fresh build path so a previous native build cannot satisfy the target.
mkdir -p build
stage=$(mktemp -d build/universal.XXXXXXXX)
trap 'rm -rf -- "$stage"' EXIT
app="$stage/DevCopyKeys.app"
archive=DevCopyKeys-macOS-universal.zip
tag=${RELEASE_TAG:-}

make check APP="$app" ARCH_FLAGS="-arch x86_64 -arch arm64 -mmacosx-version-min=12.0"
plist="$app/Contents/Info.plist"
if [[ "$tag" =~ ^v?([0-9]+\.[0-9]+\.[0-9]+)([-+].+)?$ ]]; then
    plutil -replace CFBundleShortVersionString -string "${BASH_REMATCH[1]}" "$plist"
fi
if [[ -n "${GITHUB_RUN_NUMBER:-}" ]]; then
    [[ "$GITHUB_RUN_NUMBER" =~ ^[0-9]+$ ]] || exit 1
    plutil -replace CFBundleVersion -string "$GITHUB_RUN_NUMBER" "$plist"
fi
plutil -replace LSMinimumSystemVersion -string 12.0 "$plist" 2>/dev/null ||
    plutil -insert LSMinimumSystemVersion -string 12.0 "$plist"
plutil -lint "$plist"
codesign --force --sign - "$app"

verify_app() {
    local binary="$1/Contents/MacOS/DevCopyKeys"
    test -x "$binary"
    xcrun lipo -info "$binary"
    xcrun lipo "$binary" -verify_arch x86_64 arm64
    codesign --verify --strict --all-architectures "$1"
}
verify_app "$app"
ditto -c -k --keepParent --norsrc "$app" "$stage/$archive"
ditto -x -k "$stage/$archive" "$stage/unpacked"
verify_app "$stage/unpacked/DevCopyKeys.app"
cmp "$app/Contents/Info.plist" "$stage/unpacked/DevCopyKeys.app/Contents/Info.plist"
(
    cd "$stage"
    shasum -a 256 "$archive" > "$archive.sha256"
    shasum -a 256 -c "$archive.sha256"
)
mv "$stage/$archive" "$stage/$archive.sha256" build/
echo "Verified build/$archive"

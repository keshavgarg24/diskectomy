#!/usr/bin/env bash
# Builds a universal (Apple silicon + Intel) Diskectomy.app and the zip for a GitHub release.
# Needs only the Xcode Command Line Tools. Any failure stops the script, so a stale build is never packaged.
set -euo pipefail
cd "$(dirname "$0")/.."

MIN=13.0
WORK="${BUILD_DIR:-.build}"
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" packaging/Info.plist)
APP="dist/Diskectomy.app"
ZIP="Diskectomy-$VERSION-universal.zip"

echo "→ safety checks"
swift build --product DiskectomyChecks --scratch-path "$WORK/checks"
"$(swift build --product DiskectomyChecks --scratch-path "$WORK/checks" --show-bin-path)/DiskectomyChecks"

rm -rf dist && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
slices=()
for arch in arm64 x86_64; do
  echo "→ building $arch"
  flags=(-c release --product Diskectomy --triple "$arch-apple-macosx$MIN" --scratch-path "$WORK/$arch")
  swift build "${flags[@]}"
  slices+=("$(swift build "${flags[@]}" --show-bin-path)/Diskectomy")
done
lipo -create "${slices[@]}" -output "$APP/Contents/MacOS/Diskectomy"
strip -x "$APP/Contents/MacOS/Diskectomy"

cp packaging/Info.plist "$APP/Contents/Info.plist"
cp packaging/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp LICENSE "$APP/Contents/Resources/"
printf 'APPL????' > "$APP/Contents/PkgInfo"

# Ad-hoc signature. It is not notarized, so macOS warns on first open (see README).
codesign --force --sign - --identifier com.keshavgarg.diskectomy "$APP"
codesign --verify --strict "$APP"
lipo "$APP/Contents/MacOS/Diskectomy" -verify_arch arm64 x86_64

(cd dist && ditto -c -k --keepParent Diskectomy.app "$ZIP" && shasum -a 256 "$ZIP" > "$ZIP.sha256")
echo "→ dist/$ZIP  ($(du -h "dist/$ZIP" | cut -f1 | tr -d ' '))"
cat "dist/$ZIP.sha256"

# Installed copies only accept an update that carries this signature.
if [ -f "$HOME/.diskectomy-update-key" ]; then
  swift tools/update_key.swift sign "dist/$ZIP"
else
  echo "! no update key: this release cannot be installed from inside the app (see tools/update_key.swift)"
fi

#!/usr/bin/env bash
# Builds a universal (Apple silicon + Intel) Diskectomy.app and the zip for a GitHub release.
# The app is built with Xcode (xcodebuild), because only Xcode's build extracts the App Intents metadata that Siri and
# Shortcuts need. The `diskectomy` command-line tool is built with SwiftPM and placed inside the app.
# Any failure stops the script, so a stale build is never packaged.
set -euo pipefail
cd "$(dirname "$0")/.."

MIN=13.0
WORK="${BUILD_DIR:-.build}"
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" packaging/Info.plist)
APP="dist/Diskectomy.app"
ZIP="Diskectomy-$VERSION-universal.zip"

need_universal() {
  local archs; archs=" $(lipo -archs "$1") "
  for a in arm64 x86_64; do [[ "$archs" == *" $a "* ]] || { echo "$1 is missing $a" >&2; exit 1; }; done
}

CODE_VERSION=$(sed -n 's/.*static let version = "\(.*\)".*/\1/p' Sources/DiskectomyCore/Model/SharedSettings.swift)
if [ "$CODE_VERSION" != "$VERSION" ]; then
  echo "AppInfo.version is $CODE_VERSION but Info.plist says $VERSION. Make them match." >&2
  exit 1
fi

echo "→ keeping the Xcode project in step with the sources"
python3 tools/make_xcodeproj.py >/dev/null
git diff --quiet -- xcode || echo "! xcode/Diskectomy.xcodeproj changed because files were added or removed: commit it"

echo "→ safety checks"
swift build --product DiskectomyChecks --scratch-path "$WORK/checks"
"$(swift build --product DiskectomyChecks --scratch-path "$WORK/checks" --show-bin-path)/DiskectomyChecks"

rm -rf dist && mkdir -p dist

echo "→ building the app (arm64 and x86_64)"
DD="$(pwd)/$WORK/xcode"
rm -rf "$DD"
(cd xcode && xcodebuild -project Diskectomy.xcodeproj -scheme DiskectomyApp -configuration Release \
  -derivedDataPath "$DD" -destination 'generic/platform=macOS' \
  ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO MACOSX_DEPLOYMENT_TARGET="$MIN" build) > "$WORK/xcodebuild.log" 2>&1 \
  || { tail -30 "$WORK/xcodebuild.log"; exit 1; }
cp -R "$DD/Build/Products/Release/Diskectomy.app" "$APP"
need_universal "$APP/Contents/MacOS/Diskectomy"
test -f "$APP/Contents/Resources/Metadata.appintents/extract.actionsdata" || { echo "App Intents metadata is missing" >&2; exit 1; }

echo "→ building the diskectomy command-line tool"
slices=()
for arch in arm64 x86_64; do
  flags=(-c release --product diskectomy-cli --triple "$arch-apple-macosx$MIN" --scratch-path "$WORK/$arch")
  swift build "${flags[@]}"
  slices+=("$(swift build "${flags[@]}" --show-bin-path)/diskectomy-cli")
done
lipo -create "${slices[@]}" -output "$APP/Contents/Resources/diskectomy"
strip -x "$APP/Contents/Resources/diskectomy"
chmod 755 "$APP/Contents/Resources/diskectomy"

# Ad-hoc signature. It is not notarized, so macOS warns on first open (see README).
codesign --force --sign - --identifier com.keshavgarg.diskectomy.cli "$APP/Contents/Resources/diskectomy"
codesign --force --sign - --identifier com.keshavgarg.diskectomy "$APP"
codesign --verify --strict "$APP"
need_universal "$APP/Contents/Resources/diskectomy"

(cd dist && ditto -c -k --keepParent Diskectomy.app "$ZIP" && shasum -a 256 "$ZIP" > "$ZIP.sha256")
echo "→ dist/$ZIP  ($(du -h "dist/$ZIP" | cut -f1 | tr -d ' '))"
cat "dist/$ZIP.sha256"

# Installed copies only accept an update that carries this signature.
if [ -f "$HOME/.diskectomy-update-key" ]; then
  swift tools/update_key.swift sign "dist/$ZIP"
else
  echo "! no update key: this release cannot be installed from inside the app (see tools/update_key.swift)"
fi

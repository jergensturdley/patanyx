#!/bin/sh
# Wraps the release binary in PATANYX.app so it launches from Finder, the
# Dock, Spotlight and Launchpad. macOS port only; nothing here runs upstream.
#
#   scripts/macos-app-bundle.sh [binary] [outdir]
#
# Defaults: target/release/patanyx, target/release/bundle. Writes
# PATANYX.app and PATANYX-macos-aarch64.app.zip (ditto, keeps the signature).
set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)
BIN=${1:-"$ROOT/target/release/patanyx"}
OUT=${2:-"$ROOT/target/release/bundle"}
APP="$OUT/PATANYX.app"
VERSION=$(sed -n 's/^version = "\(.*\)"/\1/p' "$ROOT/crates/app/Cargo.toml" | head -n 1)
MARK="$ROOT/packaging/brand/png/patanyx-512.png"

[ -x "$BIN" ] || { echo "no binary at $BIN (cargo build --release --bin patanyx)" >&2; exit 1; }

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/patanyx"

# Icon: the brand mark on a dark rounded square, at every size iconutil wants.
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
ICONSET="$WORK/PATANYX.iconset"
mkdir "$ICONSET"
magick -size 1024x1024 xc:none -fill '#17171b' \
    -draw 'roundrectangle 100,100 924,924 185,185' \
    \( "$MARK" -resize 600x600 \) -gravity center -composite "$WORK/icon-1024.png"
for s in 16 32 128 256 512; do
    sips -z $s $s "$WORK/icon-1024.png" --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
    d=$((s * 2))
    sips -z $d $d "$WORK/icon-1024.png" --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/PATANYX.icns"

cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>PATANYX</string>
    <key>CFBundleDisplayName</key><string>PATANYX</string>
    <key>CFBundleIdentifier</key><string>io.github.jergensturdley.patanyx</string>
    <key>CFBundleExecutable</key><string>patanyx</string>
    <key>CFBundleIconFile</key><string>PATANYX</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>$VERSION</string>
    <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSSupportsAutomaticGraphicsSwitching</key><true/>
</dict>
</plist>
EOF
plutil -lint "$APP/Contents/Info.plist" >/dev/null

# Ad-hoc signature over the whole bundle, so the plist and icon are sealed
# with the binary. Not notarized: see the release notes' first-run section.
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"

ZIP="$OUT/PATANYX-macos-aarch64.app.zip"
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"
echo "$APP"
echo "$ZIP"

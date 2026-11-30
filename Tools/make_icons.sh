#!/bin/bash
#
# Regenerates the MacDitto app icon.
#
# The icon is drawn programmatically rather than hand-painted, so it stays
# consistent across every size and can be tweaked by editing the drawing
# code.
#
# Usage:
#   ./Tools/make_icons.sh
#
# Requires Xcode's Swift toolchain.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# Compile the drawing code.
swiftc -module-cache-path "$WORK" Tools/make_icon.swift -o "$WORK/make_icon"

# Render every size the .icns format needs.
for size in 16 32 64 128 256 512 1024; do
  "$WORK/make_icon" "$size" "$WORK/icon_${size}.png" > /dev/null
done

# Assemble the iconset.
ICONSET="$WORK/AppIcon.iconset"
mkdir -p "$ICONSET"
cp "$WORK/icon_16.png"  "$ICONSET/icon_16x16.png"
cp "$WORK/icon_32.png"  "$ICONSET/icon_16x16@2x.png"
cp "$WORK/icon_32.png"  "$ICONSET/icon_32x32.png"
cp "$WORK/icon_64.png"  "$ICONSET/icon_32x32@2x.png"
cp "$WORK/icon_64.png"  "$ICONSET/icon_64x64.png"
cp "$WORK/icon_128.png" "$ICONSET/icon_64x64@2x.png"
cp "$WORK/icon_128.png" "$ICONSET/icon_128x128.png"
cp "$WORK/icon_256.png" "$ICONSET/icon_128x128@2x.png"
cp "$WORK/icon_256.png" "$ICONSET/icon_256x256.png"
cp "$WORK/icon_512.png" "$ICONSET/icon_256x256@2x.png"
cp "$WORK/icon_512.png" "$ICONSET/icon_512x512.png"
cp "$WORK/icon_1024.png" "$ICONSET/icon_512x512@2x.png"

iconutil -c icns "$ICONSET" -o "Resources/MacDitto.icns"
cp "$WORK/icon_1024.png" "Resources/icon-1024.png"

echo "Wrote Resources/MacDitto.icns"
echo "Rebuild the app with ./build_app.sh release"

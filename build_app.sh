#!/bin/bash
#
# Builds MacDitto and packages it as a macOS .app bundle.
#
# Usage:
#   ./build_app.sh          # debug build
#   ./build_app.sh release  # release build
#
# The resulting bundle is at build/MacDitto.app, and the command line helper
# at build/macditto-ctl.
#
# Signing note
# ------------
# The app is signed ad-hoc, but with an *identifier-based* designated
# requirement rather than the default cdhash-based one. macOS binds an
# Accessibility (TCC) grant to the code signature requirement of the app, and
# a cdhash requirement changes on every rebuild — which silently revokes the
# permission and breaks the global hotkeys. An identifier-based requirement
# survives rebuilds, so the user only has to grant Accessibility once.
#
# The command line helper is deliberately kept outside the bundle: nesting a
# second signed binary inside the app would require it to carry a matching
# requirement, which in turn invalidates the bundle's own signature.

set -euo pipefail

CONFIG="${1:-debug}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"

# Xcode's toolchain is required: the CommandLineTools-only Swift compiler is
# missing the SwiftUI macro plugins.
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

if [ "$CONFIG" = "release" ]; then
  swift build -c release --disable-sandbox
  BINARY=".build/release/MacDitto"
  CTL=".build/release/macditto-ctl"
else
  swift build --disable-sandbox
  BINARY=".build/debug/MacDitto"
  CTL=".build/debug/macditto-ctl"
fi

APP="$ROOT/build/MacDitto.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
mkdir -p "$APP/Contents/Resources"

cp "$BINARY" "$APP/Contents/MacOS/MacDitto"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"

# The app icon.
if [ -f "$ROOT/Resources/MacDitto.icns" ]; then
  cp "$ROOT/Resources/MacDitto.icns" "$APP/Contents/Resources/MacDitto.icns"
fi

# Copy the localisation bundles, if any. These carry the localised app name
# and any resources macOS loads per language.
for lproj in "$ROOT"/Resources/*.lproj; do
  [ -d "$lproj" ] || continue
  cp -R "$lproj" "$APP/Contents/Resources/"
done

# The helper lives beside the app, not inside it — see the note above.
cp "$CTL" "$ROOT/build/macditto-ctl"

# Sign with a stable, identifier-based requirement so the Accessibility
# permission granted by the user survives future rebuilds.
codesign --force --sign - \
  --requirements '=designated => identifier "com.macditto.app"' \
  "$APP" 2>/dev/null || echo "note: code signing skipped"

codesign --verify --deep "$APP" 2>/dev/null \
  && echo "signature: valid (identifier-based requirement)" \
  || echo "note: signature verification reported a problem"

echo "Built $APP"
echo "Helper: $ROOT/build/macditto-ctl"

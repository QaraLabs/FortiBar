#!/bin/bash
# Build script for FortiBar (macOS): creates build/FortiBar.app and FortiBar_vX.Y.Z.dmg.
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="FortiBar"
DMG_DIR="dmg_contents"

VERSION=$(sed -n 's/^[[:space:]]*version:[[:space:]]*"\(.*\)"$/\1/p' package.blood | head -n 1)
if [ -z "$VERSION" ]; then
    echo "Could not read version from package.blood" >&2
    exit 1
fi

DMG_NAME="${APP_NAME}_v${VERSION}.dmg"
APP_PATH="build/${APP_NAME}.app"

echo "Building $APP_NAME $VERSION..."
rm -rf "$DMG_DIR" "$DMG_NAME"
./scripts/build_app.sh

if [ ! -d "$APP_PATH" ]; then
    echo "Build failed: $APP_PATH not found" >&2
    exit 1
fi

echo "Creating DMG..."
trap 'rm -rf "$DMG_DIR"' EXIT
mkdir -p "$DMG_DIR"
cp -R "$APP_PATH" "$DMG_DIR/"
ln -s /Applications "$DMG_DIR/Applications"

hdiutil create -volname "$APP_NAME" \
    -srcfolder "$DMG_DIR" \
    -ov -format UDZO \
    "$DMG_NAME"

rm -rf "$DMG_DIR"

SHA256=$(shasum -a 256 "$DMG_NAME" | awk '{print $1}')
SIGNED=false
if codesign -dvv "$APP_PATH" 2>&1 | grep -q '^TeamIdentifier=[A-Z0-9]'; then
    SIGNED=true
fi

echo ""
echo "Done: $DMG_NAME"
echo "  version \"$VERSION\""
echo "  sha256 \"$SHA256\""

if [ -n "${GITHUB_OUTPUT:-}" ]; then
    {
        echo "version=$VERSION"
        echo "dmg=$DMG_NAME"
        echo "sha256=$SHA256"
        echo "app=$APP_PATH"
        echo "signed=$SIGNED"
    } >> "$GITHUB_OUTPUT"
fi

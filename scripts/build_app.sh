#!/bin/bash
# Builds build/FortiBar.app from the Blood sources. Apple silicon, macOS 15 or later.
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION=$(sed -n 's/^[[:space:]]*version:[[:space:]]*"\(.*\)"$/\1/p' package.blood | head -n 1)
if [ -z "$VERSION" ]; then
    echo "Could not read version from package.blood" >&2
    exit 1
fi

APP=build/FortiBar.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
blood build fortibar.main --opt 3 --lto thin -o "$APP/Contents/MacOS/FortiBar"

PLIST="$APP/Contents/Info.plist"
plutil -create xml1 "$PLIST"
put() { plutil -insert "$1" "-$2" "$3" "$PLIST"; }
put CFBundleName string FortiBar
put CFBundleExecutable string FortiBar
put CFBundleIdentifier string com.romanvassilchenko.FortiBar
put CFBundlePackageType string APPL
put CFBundleShortVersionString string "$VERSION"
put CFBundleVersion string "$VERSION"
put CFBundleIconFile string AppIcon
put LSMinimumSystemVersion string 15.0
put LSUIElement bool true

SET=$(mktemp -d)/AppIcon.iconset
trap 'rm -rf "$(dirname "$SET")"' EXIT
mkdir "$SET"
ICONS=assets/AppIcon.appiconset
for s in 16 32 128 256 512; do
    cp "$ICONS/icon_${s}x$s.png" "$SET/"
    cp "$ICONS/icon_$((s * 2))x$((s * 2)).png" "$SET/icon_${s}x$s@2x.png"
done
iconutil -c icns "$SET" -o "$APP/Contents/Resources/AppIcon.icns"

# Stable signing identity keeps Keychain access across rebuilds. Ad hoc otherwise.
SIGN_NAMES=("Apple Development:" "FortiBar Self-Signed")
IDENTITY="${SIGN_IDENTITY:-}"
if [ -z "$IDENTITY" ]; then
    IDENTITIES=$(security find-identity -p codesigning 2>/dev/null || true)
    for name in "${SIGN_NAMES[@]}"; do
        IDENTITY=$(awk -v name="\"$name" 'index($0, name) {print $2; exit}' <<< "$IDENTITIES")
        [ -n "$IDENTITY" ] && break
    done
fi
codesign --force --options runtime --timestamp=none --sign "${IDENTITY:--}" "$APP"
codesign --verify --deep --strict "$APP"
echo "Built $APP $VERSION ($(du -sh "$APP" | cut -f1 | tr -d ' '))"

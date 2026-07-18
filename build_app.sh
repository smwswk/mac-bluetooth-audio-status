#!/bin/sh
set -eu

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_PATH="${1:-$SCRIPT_DIR/dist/Bluetooth Audio Status.app}"

if [ -e "$APP_PATH" ]; then
  echo "Refusing to overwrite existing app: $APP_PATH" >&2
  exit 1
fi

mkdir -p "$(dirname "$APP_PATH")"
/usr/bin/osacompile -o "$APP_PATH" "$SCRIPT_DIR/app/main.applescript"
install -m 755 "$SCRIPT_DIR/bluetooth_audio_status.sh" \
  "$APP_PATH/Contents/Resources/bluetooth_audio_status.sh"

/usr/bin/plutil -replace CFBundleIdentifier \
  -string io.github.smwswk.mac-bluetooth-audio-status \
  "$APP_PATH/Contents/Info.plist"
/usr/bin/plutil -replace CFBundleShortVersionString -string 1.0.0 \
  "$APP_PATH/Contents/Info.plist"
/usr/bin/plutil -replace CFBundleVersion -string 1 \
  "$APP_PATH/Contents/Info.plist"
/usr/bin/codesign --force --deep --sign - "$APP_PATH" >/dev/null
/usr/bin/codesign --verify --deep --strict "$APP_PATH"

printf 'Built %s\n' "$APP_PATH"

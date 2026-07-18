#!/bin/sh
set -eu

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TEMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TEMP_DIR"' EXIT
APP_PATH="$TEMP_DIR/Bluetooth Audio Status.app"

"$ROOT/build_app.sh" "$APP_PATH" >/dev/null
test -x "$APP_PATH/Contents/MacOS/applet"
test -x "$APP_PATH/Contents/Resources/bluetooth_audio_status.sh"
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP_PATH/Contents/Info.plist")" = \
  "io.github.smwswk.mac-bluetooth-audio-status"
/usr/bin/codesign --verify --deep --strict "$APP_PATH"

printf '%s\n' 'app build test passed'

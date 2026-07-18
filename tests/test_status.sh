#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$ROOT/bluetooth_audio_status.sh"
TEMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TEMP_DIR"' EXIT

PROFILE='Audio:

    Devices:

        Built-in Microphone:

          Input Channels: 1
          Current SampleRate: 48000
          Transport: Built-in

        Example Headphones:

          Input Channels: 1
          Current SampleRate: 16000
          Transport: Bluetooth

        Example Headphones:

          Output Channels: 2
          Current SampleRate: 44100
          Transport: Bluetooth'

CODEC_LINE="2026-07-18 11:32:26.000 Df coreaudiod[1:1] 'aac ' encoder configuration: bitrate = 192000"

STATUS="$(
  HOME="$TEMP_DIR/home" \
  BT_AUDIO_CURRENT_OUTPUT="Example Headphones" \
  BT_AUDIO_CURRENT_INPUT="Built-in Microphone" \
  BT_AUDIO_PROFILE_TEXT="$PROFILE" \
  BT_AUDIO_CODEC_LINE="$CODEC_LINE" \
  "$SCRIPT"
)"

grep -q 'Route: A2DP stereo path' <<<"$STATUS"
grep -q 'Output format: 44.1 kHz / 2 channels' <<<"$STATUS"
grep -q 'Bluetooth codec: AAC 192 kbps' <<<"$STATUS"

FAKE_SWITCH="$TEMP_DIR/SwitchAudioSource"
SWITCH_LOG="$TEMP_DIR/switch.log"
cat >"$FAKE_SWITCH" <<'SH'
#!/bin/sh
printf '%s\n' "$*" >>"$SWITCH_LOG"
SH
chmod +x "$FAKE_SWITCH"

HOME="$TEMP_DIR/home" \
SWITCH_AUDIO_SOURCE_BIN="$FAKE_SWITCH" \
SWITCH_LOG="$SWITCH_LOG" \
BT_AUDIO_CURRENT_OUTPUT="Example Headphones" \
BT_AUDIO_CURRENT_INPUT="Example Headphones" \
BT_AUDIO_PROFILE_TEXT="$PROFILE" \
"$SCRIPT" --repair >/dev/null

grep -q -- '-t input -s Built-in Microphone' "$SWITCH_LOG"
grep -q -- '-t output -s Example Headphones' "$SWITCH_LOG"

printf '%s\n' 'status and repair tests passed'

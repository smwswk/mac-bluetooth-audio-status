#!/bin/bash

set -u

switch_audio="${SWITCH_AUDIO_SOURCE_BIN:-/opt/homebrew/bin/SwitchAudioSource}"
state_dir="${XDG_STATE_HOME:-${HOME}/.local/state}/bluetooth-audio-status"
codec_cache="${state_dir}/codec.txt"
mode="status"
device_arg=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --repair)
      mode="repair"
      shift
      ;;
    --device)
      if [[ $# -lt 2 ]]; then
        printf '%s\n' '--device requires a Bluetooth audio device name' >&2
        exit 2
      fi
      device_arg="$2"
      shift 2
      ;;
    -h|--help)
      printf '%s\n' 'Usage: bluetooth_audio_status.sh [--device NAME] [--repair]'
      exit 0
      ;;
    *)
      printf 'Unknown argument: %s\n' "$1" >&2
      exit 2
      ;;
  esac
done

/bin/mkdir -p "$state_dir"

current_device() {
  local device_type="$1"
  if [[ "$device_type" == "output" && -n "${BT_AUDIO_CURRENT_OUTPUT:-}" ]]; then
    printf '%s' "$BT_AUDIO_CURRENT_OUTPUT"
    return
  fi
  if [[ "$device_type" == "input" && -n "${BT_AUDIO_CURRENT_INPUT:-}" ]]; then
    printf '%s' "$BT_AUDIO_CURRENT_INPUT"
    return
  fi
  if [[ -x "$switch_audio" ]]; then
    "$switch_audio" -c -t "$device_type" 2>/dev/null || printf 'Unknown'
  else
    printf 'SwitchAudioSource not installed'
  fi
}

audio_field() {
  local target="$1"
  local role="$2"
  local wanted="$3"
  printf '%s\n' "$audio_profile" |
    /usr/bin/awk -v target="$target" -v role="$role" -v wanted="$wanted" '
      $0 == "        " target ":" {
        in_target = 1
        matched_role = 0
        next
      }
      in_target && /^        [^ ]/ {
        in_target = 0
      }
      in_target && role == "output" && /Output Channels:/ {
        matched_role = 1
        if (wanted == "channels") {
          value = $0
          sub(/^.*Output Channels: /, "", value)
          print value
          exit
        }
      }
      in_target && role == "input" && /Input Channels:/ {
        matched_role = 1
        if (wanted == "channels") {
          value = $0
          sub(/^.*Input Channels: /, "", value)
          print value
          exit
        }
      }
      in_target && matched_role && /Current SampleRate:/ && wanted == "rate" {
        value = $0
        sub(/^.*Current SampleRate: /, "", value)
        print value
        exit
      }
      in_target && matched_role && /Transport:/ && wanted == "transport" {
        value = $0
        sub(/^.*Transport: /, "", value)
        print value
        exit
      }
    '
}

find_device() {
  local role="$1"
  local transport="$2"
  printf '%s\n' "$audio_profile" |
    /usr/bin/awk -v role="$role" -v transport="$transport" '
      /^        [^ ]/ {
        name = $0
        sub(/^        /, "", name)
        sub(/:$/, "", name)
        matched_role = 0
      }
      role == "output" && /Output Channels:/ { matched_role = 1 }
      role == "input" && /Input Channels:/ { matched_role = 1 }
      matched_role && $0 ~ "Transport: " transport "$" {
        print name
        exit
      }
    '
}

recent_codec() {
  local target="$1"
  local codec_line bitrate stamp display cached_target cached_display

  if [[ -n "${BT_AUDIO_CODEC_LINE:-}" ]]; then
    codec_line="$BT_AUDIO_CODEC_LINE"
  else
    codec_line="$(/usr/bin/log show --last 10m --style compact \
      --predicate '(process == "coreaudiod") AND (eventMessage CONTAINS[c] "encoder configuration")' \
      2>/dev/null | /usr/bin/grep "'aac '" | /usr/bin/tail -1)"
  fi

  if [[ -z "$codec_line" ]]; then
    if [[ -s "$codec_cache" ]]; then
      IFS='|' read -r cached_target cached_display <"$codec_cache"
      if [[ "$cached_target" == "$target" && -n "$cached_display" ]]; then
        printf '%s (cached; play audio and refresh to verify)' "$cached_display"
        return
      fi
    fi
    printf 'Not detected (play audio, then refresh)'
    return
  fi

  bitrate="$(printf '%s\n' "$codec_line" | /usr/bin/sed -nE 's/.*bitrate = ([0-9]+).*/\1/p')"
  stamp="$(printf '%s\n' "$codec_line" | /usr/bin/awk '{print $2}' | /usr/bin/cut -d. -f1)"
  if [[ -n "$bitrate" ]]; then
    display="AAC $((bitrate / 1000)) kbps"
  else
    display="AAC"
  fi
  printf '%s|%s\n' "$target" "$display" >"$codec_cache"
  printf '%s (recent log %s)' "$display" "$stamp"
}

repair_audio() {
  local target="$1"
  local built_in_input

  if [[ -z "$target" ]]; then
    printf 'Repair failed: no Bluetooth output device was detected.' >&2
    return 1
  fi
  if [[ ! -x "$switch_audio" ]]; then
    printf 'Repair failed: SwitchAudioSource is not installed.' >&2
    return 1
  fi

  built_in_input="${BT_AUDIO_BUILT_IN_INPUT:-$(find_device input Built-in)}"
  if [[ -z "$built_in_input" ]]; then
    printf 'Repair failed: no built-in microphone was detected.' >&2
    return 1
  fi

  "$switch_audio" -t input -s "$built_in_input" >/dev/null
  "$switch_audio" -t output -s "$target" >/dev/null
  printf 'Input set to %s; output set to %s.' "$built_in_input" "$target"
}

current_output="$(current_device output)"
current_input="$(current_device input)"
if [[ -n "${BT_AUDIO_PROFILE_TEXT:-}" ]]; then
  audio_profile="$BT_AUDIO_PROFILE_TEXT"
else
  audio_profile="$(/usr/sbin/system_profiler SPAudioDataType -detailLevel mini 2>/dev/null)"
fi

target_name="${device_arg:-${BT_AUDIO_DEVICE:-}}"
current_output_transport="$(audio_field "$current_output" output transport)"
if [[ -z "$target_name" ]]; then
  if [[ "$current_output_transport" == "Bluetooth" ]]; then
    target_name="$current_output"
  else
    target_name="$(find_device output Bluetooth)"
  fi
fi

if [[ "$mode" == "repair" ]]; then
  repair_audio "$target_name"
  exit $?
fi

if [[ -z "$target_name" ]]; then
  printf '%s\n' 'No Bluetooth audio output was detected.'
  printf '%s' 'Connect a headset, then choose Refresh.'
  exit 0
fi

target_transport="$(audio_field "$target_name" output transport)"
input_transport="$(audio_field "$current_input" input transport)"
sample_rate="$(audio_field "$target_name" output rate)"
output_channels="$(audio_field "$target_name" output channels)"

if [[ "$current_output" != "$target_name" ]]; then
  route_status="Not using the detected Bluetooth headset"
  verdict="Choose Repair to select it as the output device."
  codec="Not active"
elif [[ "$target_transport" != "Bluetooth" ]]; then
  route_status="Current output is not reported as Bluetooth"
  verdict="Reconnect the headset, then refresh."
  codec="Not active"
elif [[ "$input_transport" == "Bluetooth" || "$current_input" == "$target_name" ]]; then
  route_status="Warning: headset microphone is active"
  verdict="Choose Repair to return input to the built-in microphone."
  codec="$(recent_codec "$target_name")"
elif [[ "$output_channels" == "2" ]]; then
  route_status="A2DP stereo path"
  verdict="Normal music path. Repairing again will not upgrade the codec."
  codec="$(recent_codec "$target_name")"
else
  route_status="Unexpected output channel state"
  verdict="Choose Repair, then restart audio playback."
  codec="$(recent_codec "$target_name")"
fi

if [[ "$sample_rate" =~ ^[0-9]+$ ]]; then
  if (( sample_rate % 1000 == 0 )); then
    sample_display="$((sample_rate / 1000)) kHz"
  else
    sample_display="$(/usr/bin/awk -v rate="$sample_rate" 'BEGIN { printf "%.1f kHz", rate / 1000 }')"
  fi
else
  sample_display="Not detected"
fi

printf 'Headset: %s\n\n' "$target_name"
printf 'Current output: %s\n' "$current_output"
printf 'Current input: %s\n' "$current_input"
printf 'Route: %s\n' "$route_status"
printf 'Output format: %s / %s channels\n' "$sample_display" "${output_channels:-unknown}"
printf 'Bluetooth codec: %s\n\n' "$codec"
printf 'Assessment: %s' "$verdict"

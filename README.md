# Mac Bluetooth Audio Status

A small macOS GUI that shows the Bluetooth audio route instead of pretending a
codec switch succeeded.

It reports:

- current input and output devices;
- Bluetooth transport, sample rate, and output channel count;
- A2DP stereo versus headset-microphone risk;
- the most recent AAC bitrate exposed by the macOS audio log;
- whether a repair would help.

The **Repair** button selects the built-in microphone and the detected Bluetooth
headset as output. It does not claim to install or force codecs that macOS and
the headset did not negotiate.

## Requirements

- macOS 10.15 or later;
- Python is not required;
- [`SwitchAudioSource`](https://github.com/deweller/switchaudio-osx):

```sh
brew install switchaudio-osx
```

## Build

```sh
./build_app.sh
open "dist/Bluetooth Audio Status.app"
```

The build is ad-hoc signed locally. The script refuses to overwrite an existing
app bundle.

## Command Line

```sh
./bluetooth_audio_status.sh
./bluetooth_audio_status.sh --repair
./bluetooth_audio_status.sh --device "Headphone Name"
```

Automatic detection prefers the current Bluetooth output. If another output is
active, it selects the first Bluetooth output reported by `system_profiler`.

## What It Can and Cannot Prove

The current route, channel count, and sample rate come from macOS device state.
AAC bitrate comes from the latest matching `coreaudiod` encoder log and is
explicitly labeled as recent or cached. macOS does not expose every negotiated
Bluetooth codec through a stable public command-line API, so an absent codec is
reported as unknown rather than guessed.

No audio content is recorded or inspected.

## Test

```sh
bash tests/test_status.sh
sh tests/test_build.sh
sh -n bluetooth_audio_status.sh build_app.sh tests/test_status.sh tests/test_build.sh
```

## License

MIT

# ipcpa_songs

Offline church song reader built with Flutter.

## Public Repository Scope

This public repository is a portfolio-safe version of the project.

It includes:

- the Flutter application code
- a small demo catalog for local testing
- the public privacy policy page in Brazilian Portuguese

It does not include the full production song catalog.

## Catalog Strategy

The project is designed to support two bundled datasets:

- **Public demo catalog:** `songs/*.md` → `generated/songs.public.json`
- **Private production catalog:** `private/songs/*.md` → `generated/songs.private.json`

At runtime, the app loads:

1. `generated/songs.private.json`, when present
2. otherwise `generated/songs.public.json`

This keeps the public repository runnable without redistributing the full real-world lyrics catalog.

## Useful Commands

- **Build the public demo dataset:** `python3 scripts/build_songs_json.py`
- **Build a private local dataset:** `python3 scripts/build_songs_json.py --songs-dir private/songs --output generated/songs.private.json`
- **Run tests:** `flutter test`

## Privacy Policy Page

The public page under `docs/privacy-policy.html` is intentionally written in Brazilian Portuguese because it is meant for end users and store review.

## Getting Started

### Android emulator workaround

On some Linux setups, the Android Emulator may hang during startup with the default GPU backend. This repository includes a helper launcher that starts an AVD with a safer configuration:

- list available AVDs: `scripts/start_android_emulator.sh --list`
- start an AVD: `scripts/start_android_emulator.sh "Pixel_7_API_34"`

Default flags:

- `-no-snapshot`
- `-gpu off`

Optional overrides:

- `EMULATOR_GPU_MODE=swiftshader_indirect scripts/start_android_emulator.sh "Pixel_7_API_34"`
- `ANDROID_SDK_ROOT=/path/to/Android/Sdk scripts/start_android_emulator.sh "Pixel_7_API_34"`

After the emulator is booted, run the app with Flutter or Android Studio as usual.

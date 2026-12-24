# Cadence Music

A Flutter Android music player and direct-audio / RSS podcast downloader that stores songs in **both private app storage and public device storage (`Music/Cadence/`)**.

## Download APK

Grab the latest Android APK from the [**Releases**](https://github.com/kutty-tech07/cadence-music/releases) page (`CadenceMusic-v1.0.apk`), or install on a connected device via:

```bash
adb install CadenceMusic-v1.0.apk
```

### Android compatibility
- Android **7.0 (API 24)** – **16 (API 36)** (`compileSdk 37`)
- Universal APK: `arm64-v8a`, `armeabi-v7a`, `x86_64`

## Features
- **Direct link & RSS/podcast downloading**: Paste `.mp3`, `.m4a`, `.wav`, `.ogg`, `.flac`, `.aac`, or RSS/Atom feed URLs with live progress, cancel, and retry.
- **Dual storage**: Choose **Both** (default), **App Only**, or **Device Only**. Uses Android **MediaStore** (`Music/Cadence/`) on Android 10+ and legacy external Music storage with media scan on Android ≤ 9.
- **Full playback engine**: Background playback, lock-screen & notification controls (`just_audio` + `just_audio_background`), shuffle, repeat (`off` / `all` / `one`), playback speed (`0.75×`–`2.0×`), and drag-to-reorder queue.
- **Audio effects**: Hardware 5-band Android Equalizer with presets and Loudness/Bass Boost (`AndroidLoudnessEnhancer`).
- **Library & extras**: SQLite library with search, sorting, favorites, smart & custom reorderable playlists, synced `.lrc` lyrics with auto-scroll & tap-to-seek, sleep timer with fade-out, custom cover art, and tag editing.
- **Storage tools**: Import existing local audio files, sync copies between app and device storage, verify broken links, and selectively delete app or device copies.

## Build from source

```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter build apk --release
```

Note: The prebuilt `v1.0.0` APK is signed with the default debug keystore for sideloading. Configure your own release signing key in `android/app/build.gradle.kts` before store distribution.

# Cadence Music

A Flutter Android music player and direct-audio / RSS podcast downloader that stores songs in **both private app storage and public device storage (`Music/Cadence/`)**.

## Download APK for Android

Tap the link below on your Android phone to download directly:

- **Most modern Android phones (`arm64-v8a`, 20.0 MB):**
  [**Download CadenceMusic-v1.0-arm64-v8a.apk**](https://github.com/kutty-tech07/cadence-music/raw/main/apk/CadenceMusic-v1.0-arm64-v8a.apk)
- **Older 32-bit Android phones (`armeabi-v7a`, 17.8 MB):**
  [**Download CadenceMusic-v1.0-armeabi-v7a.apk**](https://github.com/kutty-tech07/cadence-music/raw/main/apk/CadenceMusic-v1.0-armeabi-v7a.apk)

### How to install on Android
1. Download **`CadenceMusic-v1.0-arm64-v8a.apk`** (recommended for almost all Android phones).
2. Open the **Files** (or **Downloads**) app and tap the downloaded `.apk`.
3. If prompted, tap **Settings** → enable **Allow from this source** (*Install unknown apps*), then go back.
4. Tap **Install**. *(If Google Play Protect flags an unrecognized app, that is normal for a newly built sideloaded APK signed with a debug key.)*
5. Open **Cadence Music**, allow **Notifications** (for lock-screen playback controls), then open **Downloads** to paste a direct audio link or podcast RSS feed.

### Android compatibility
- Android **7.0 (API 24)** – **16 (API 36)** (`compileSdk 37`)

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
flutter build apk --release --split-per-abi
```

Note: The prebuilt `v1.0.0` APKs are signed with the default debug keystore for sideloading. Configure your own release signing key in `android/app/build.gradle.kts` before store distribution.

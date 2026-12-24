# Cadence Music

A Flutter Android music player and direct-audio / RSS podcast downloader that stores songs in **both private app storage and public device storage (`Music/Cadence/`)** — plus **Track Radar** to detect now-playing songs from Spotify & other players and fetch playlist details.

## Download APK for Android (v1.1.0)

Tap the link below on your Android phone to download directly:

- **Most modern Android phones (`arm64-v8a`, 20.2 MB):**
  [**Download CadenceMusic-v1.1-arm64-v8a.apk**](https://github.com/kutty-tech07/cadence-music/raw/main/apk/CadenceMusic-v1.1-arm64-v8a.apk)
- **Older 32-bit Android phones (`armeabi-v7a`, 18.0 MB):**
  [**Download CadenceMusic-v1.1-armeabi-v7a.apk**](https://github.com/kutty-tech07/cadence-music/raw/main/apk/CadenceMusic-v1.1-armeabi-v7a.apk)

### How to install on Android
1. Download **`CadenceMusic-v1.1-arm64-v8a.apk`** (recommended for almost all Android phones).
2. Open the **Files** (or **Downloads**) app and tap the downloaded `.apk`.
3. If prompted, tap **Settings** → enable **Allow from this source** (*Install unknown apps*), then go back.
4. Tap **Install**. *(If Google Play Protect flags an unrecognized app, that is normal for a newly built sideloaded APK signed with a debug key.)*
5. Open **Cadence Music**, allow **Notifications**, and optionally enable **Notification Access** inside the **Radar** tab to detect songs playing in other apps.

### Android compatibility
- Android **7.0 (API 24)** – **16 (API 36)** (`compileSdk 37`)

## Features
- **Track Radar (New in v1.1.0)**:
  - Live now-playing detection from **Spotify, YouTube Music, Apple Music, JioSaavn, Gaana, Wynk, SoundCloud, Deezer, TIDAL, VLC**, and more using Android `NotificationListenerService` + `MediaSessionManager`.
  - **Android Share Sheet** support: Share a song title or link from another app straight into Cadence Music.
  - **Playlist & track link fetcher**: Paste **Deezer** playlist/album/track links (full tracklist), **Spotify** public track/album/playlist links (oEmbed metadata), or **M3U/M3U8** playlist URLs — or import **CSV / TXT / M3U** tracklists (including Exportify exports).
  - **Open-audio search & links**: Search **Internet Archive** public-domain / Creative Commons audio for direct downloads, view/copy official search links (**Bandcamp, Jamendo, YouTube Music, Spotify, Web**), or pre-fill the **Downloads** form with detected metadata.
- **Direct link & RSS/podcast downloading**: Paste `.mp3`, `.m4a`, `.wav`, `.ogg`, `.flac`, `.aac`, or RSS/Atom feed URLs with live progress, cancel, and retry.
- **Dual storage**: Choose **Both** (default), **App Only**, or **Device Only**. Uses Android **MediaStore** (`Music/Cadence/`) on Android 10+ and legacy external Music storage with media scan on Android ≤ 9.
- **Full playback engine**: Background playback, lock-screen & notification controls (`just_audio` + `just_audio_background`), shuffle, repeat (`off` / `all` / `one`), playback speed (`0.75×`–`2.0×`), and drag-to-reorder queue.
- **Audio effects**: Hardware 5-band Android Equalizer with presets and Loudness/Bass Boost (`AndroidLoudnessEnhancer`).
- **Library & extras**: SQLite library (v2) with search, sorting, favorites, smart & custom reorderable playlists, synced `.lrc` lyrics with auto-scroll & tap-to-seek, sleep timer with fade-out, custom cover art, and tag editing.

## Build from source

```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter build apk --release --split-per-abi
```

Note: The prebuilt `v1.1.0` APKs are signed with the default debug keystore for sideloading. Configure your own release signing key in `android/app/build.gradle.kts` before store distribution.

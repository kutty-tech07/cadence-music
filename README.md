# Cadence Music

A Flutter Android music player and direct-audio / RSS podcast downloader that stores songs in **both private app storage and public device storage (`Music/Cadence/`)** — plus **Listening History**, **user-managed site bookmarks**, and a **built-in WebView browser**.

## Download APK for Android (v1.3.0)

Open the link below **in Chrome on your Android phone** (not on a PC with BlueStacks):

- **Most modern Android phones (`arm64-v8a`, 20.4 MB):**
  [**Download CadenceMusic-v1.3-arm64-v8a.apk**](https://github.com/kutty-tech07/cadence-music/raw/main/apk/CadenceMusic-v1.3-arm64-v8a.apk)
- **Older 32-bit Android phones (`armeabi-v7a`, 18.1 MB):**
  [**Download CadenceMusic-v1.3-armeabi-v7a.apk**](https://github.com/kutty-tech07/cadence-music/raw/main/apk/CadenceMusic-v1.3-armeabi-v7a.apk)

### What's new in v1.3.0
- **Choose Site / Custom Source Manager**: Pre-loaded with legal defaults (**Internet Archive Audio**, **Jamendo**, **Bandcamp**, **Spotify Web**, **YouTube Music**, **Web Search**), plus **Add Custom Site** (any URL with `{query}` placeholder), enable/disable toggles, removal, and reset.
- **In-App Player Listening History (SQLite DB v3)**: Automatically logs every song played *inside Cadence* (zero extra permissions — no Notification Access required!). View **Total Plays**, **Top Artists**, timestamped **Recently Played**, and copy your history as **CSV**.
- **Now Playing "Sites" Button**: Look up the song currently playing inside Cadence across your chosen sites in one tap.
- **Still clean & minimal permissions**: No `BIND_NOTIFICATION_LISTENER_SERVICE` and no `READ_MEDIA_AUDIO`.

### Android compatibility
- Android **7.0 (API 24)** – **16 (API 36)** (`compileSdk 37`)

## Build from source

```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter build apk --release --split-per-abi
```

Note: Prebuilt APKs are signed with the default debug keystore for sideloading. Configure a release keystore in `android/app/build.gradle.kts` before store distribution.

# Cadence Music

A Flutter Android music player and direct-audio / RSS podcast downloader that stores songs in **both private app storage and public device storage (`Music/Cadence/`)** — plus **Radar & Built-in Browser** to fetch song/playlist details from links, browse sites (including Spotify Web) inside the app, and find open-audio download links.

## Download APK for Android (v1.2.0)

Tap the link below on your Android phone to download directly:

- **Most modern Android phones (`arm64-v8a`, 20.3 MB):**
  [**Download CadenceMusic-v1.2-arm64-v8a.apk**](https://github.com/kutty-tech07/cadence-music/raw/main/apk/CadenceMusic-v1.2-arm64-v8a.apk)
- **Older 32-bit Android phones (`armeabi-v7a`, 18.0 MB):**
  [**Download CadenceMusic-v1.2-armeabi-v7a.apk**](https://github.com/kutty-tech07/cadence-music/raw/main/apk/CadenceMusic-v1.2-armeabi-v7a.apk)

### What changed in v1.2.0
- **Removed Notification Access (`BIND_NOTIFICATION_LISTENER_SERVICE`) & `READ_MEDIA_AUDIO`** so the APK has a clean, minimal permission footprint and avoids Google Play Protect's Notification-Listener sideloading block.
- **Built-in WebView Browser**: Browse **Spotify Web**, **Internet Archive**, **Jamendo**, **Bandcamp**, **YouTube Music**, or any web page directly inside Cadence Music.
  - Contextual **Fetch in Radar** button captures the current Spotify/YouTube/SoundCloud/Deezer/M3U link right from the browser.
  - Any direct audio file link (`.mp3`, `.m4a`, `.wav`, `.ogg`, `.flac`, `.aac`) tapped in the browser is intercepted and offered for **dual-storage download** into both App & Device storage.
- **Expanded Radar Link Fetcher**: Paste or share a **Spotify, YouTube / YouTube Music, SoundCloud, Deezer, M3U/M3U8, direct audio URL**, or just type a song name to pull metadata, search **Internet Archive** open-audio downloads, and open curated sites inside the built-in browser.

### How to install on Android
1. Download **`CadenceMusic-v1.2-arm64-v8a.apk`** directly on your phone.
2. Open **Files / Downloads**, tap the APK, allow **Install unknown apps** if prompted, and tap **Install**.
3. Open **Cadence Music**, allow **Notifications** (for playback controls), and open **Radar** to fetch links or browse sites inside the app.

### Android compatibility
- Android **7.0 (API 24)** – **16 (API 36)** (`compileSdk 37`)

## Build from source

```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter build apk --release --split-per-abi
```

Note: The prebuilt `v1.2.0` APKs are signed with the default debug keystore for sideloading. Configure your own release signing key in `android/app/build.gradle.kts` before store distribution.

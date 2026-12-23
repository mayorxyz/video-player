# Kinetik Player (Flutter)

Native Android and Windows port of Kinetik Player powered by `media_kit` (`libmpv`).

## Requirements
- Flutter SDK **3.24+** (Dart **3.4+**)
- Android builds: Android SDK (API 34+), JDK 17+
- Windows builds: Windows 10/11 + Visual Studio 2022 ("Desktop development with C++")

## Install dependencies & analyze
```bash
cd flutter_app
flutter pub get
flutter analyze
```

## Build & Run

### Android APK
```bash
flutter build apk --release
# Output: build/app/outputs/flutter-apk/app-release.apk
# Install on a connected device:
flutter install
# Or run in debug/release mode:
flutter run -d android
```

### Windows App
```bash
flutter config --enable-windows-desktop
flutter build windows --release
# Output: build/windows/x64/runner/Release/kinetik_player.exe
# Run directly:
.\build\windows\x64\runner\Release\kinetik_player.exe
```

## Permissions
- **Android 13+**: `READ_MEDIA_VIDEO`, `READ_MEDIA_AUDIO`, `POST_NOTIFICATIONS`
- **Android 12 and below**: `READ_EXTERNAL_STORAGE`
- **Network / Streams / Downloads**: `INTERNET`, `WAKE_LOCK`
- **Windows**: Standard desktop filesystem access via folder/file picker.

## Notes
- No mock or placeholder media items are seeded; scan a folder or pick local files/URLs to populate your library.
- `media_kit` (libmpv) handles local video/audio codecs (MKV, HEVC, FLAC, Opus, ALAC, MP4, WebM, MOV), HLS `.m3u8` live streams, 0–200% VLC-style volume boost, 5-band audio equalizer (`af` filter chain), subtitle/audio track switching, and native frame screenshots.

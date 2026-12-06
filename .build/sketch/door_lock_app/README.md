#line 1 "/Users/psl/hanif_3.0/Door-lock-ai-main/door_lock_app/README.md"
# Smart Door Lock Flutter App

Mobile/Desktop/Web controller for the ESP32 AI Door Lock (`Door-lock-ai-main.ino`).

## Setup & Run

1. Upload the updated [Door-lock-ai-main.ino](../Door-lock-ai-main.ino) to your ESP32.
2. Generate platform runner folders (`android/`, `ios/`, `macos/`, `web/`) if not present yet:
   ```bash
   cd door_lock_app
   flutter create .
   flutter pub get
   flutter run
   ```

## Local HTTP Permissions (Android / iOS)

Because the ESP32 serves HTTP over your local LAN (`http://10.81.100.72`):

- **Android** (`android/app/src/main/AndroidManifest.xml`): add `android:usesCleartextTraffic="true"` on `<application>` and `<uses-permission android:name="android.permission.INTERNET"/>`.
- **iOS** (`ios/Runner/Info.plist`): add `NSAppTransportSecurity` with `NSAllowsLocalNetworking` = `true` (or `NSAllowsArbitraryLoads` = `true`).

# SYNAPSE X – Flutter app

## Setup
1. `flutter create .` (inside this folder, generates android/ios folders), then keep the provided `lib/` and `pubspec.yaml`.
2. `flutter pub get`
3. Android: add to `android/app/src/main/AndroidManifest.xml` (inside <manifest>):
   ```xml
   <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
   <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
   ```
4. `flutter run` (Flutter 3.22+ recommended)

## Screens
Splash → Login/Sign Up (+ Continue in Offline Mode) → Dashboard, AI Scanner, Hazard Map, 3D Digital Twin, Reports, Profile/Settings.

## Offline mode
Everything is stored locally (shared_preferences). Hazards saved offline are marked "pending" and uploaded via Profile → Sync now.

## TODO hooks
- Real YOLO11n TFLite inference: `ScannerScreen._tick()`
- Firebase Auth: `LoginScreen._submit()`
- Firestore sync: `AppState.syncNow()`
- Google Maps: replace `MapScreen` custom canvas

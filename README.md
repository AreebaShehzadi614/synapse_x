<div align="center">

<img src="assets/icon/logo.png" alt="SYNAPSE X logo" width="120" onerror="this.style.display='none'"/>

# 🚧 SYNAPSE X

### AI-Powered Road Intelligence Platform

**`Detect.`** &nbsp;·&nbsp; **`Predict.`** &nbsp;·&nbsp; **`Protect.`**

*Making Roads Smarter. Making Journeys Safer.*

<br/>

![Flutter](https://img.shields.io/badge/Flutter-Dart%203-02569B?style=for-the-badge&logo=flutter&logoColor=white)
![TensorFlow Lite](https://img.shields.io/badge/TensorFlow%20Lite-YOLO11n-FF6F00?style=for-the-badge&logo=tensorflow&logoColor=white)
![Firebase](https://img.shields.io/badge/Firebase-Auth%20%7C%20Firestore-FFCA28?style=for-the-badge&logo=firebase&logoColor=black)
![Gemini](https://img.shields.io/badge/Google-Gemini-8E75B2?style=for-the-badge&logo=googlegemini&logoColor=white)
![OpenStreetMap](https://img.shields.io/badge/OpenStreetMap-Maps-7EBC6F?style=for-the-badge&logo=openstreetmap&logoColor=white)

![Platform](https://img.shields.io/badge/Platform-Android-3DDC84?style=flat-square&logo=android&logoColor=white)
![Languages](https://img.shields.io/badge/UI-English%20%7C%20اردو-7C3AED?style=flat-square)
![Offline First](https://img.shields.io/badge/Offline--First-Yes-success?style=flat-square)
![Status](https://img.shields.io/badge/Status-Academic%20Prototype-orange?style=flat-square)

</div>

---

## 📑 Table of Contents

| | | |
|---|---|---|
| [1. Overview](#1-overview) | [7. AI Model](#7-ai-model) | [13. Build Notes and Troubleshooting](#13-build-notes-and-troubleshooting) |
| [2. Key Features](#2-key-features) | [8. Data Model and Storage](#8-data-model-and-storage) | [14. Permissions](#14-permissions) |
| [3. Screens](#3-screens) | [9. Security](#9-security) | [15. Limitations](#15-limitations) |
| [4. System Architecture](#4-system-architecture) | [10. Project Structure](#10-project-structure) | [16. Future Work](#16-future-work) |
| [5. Technology Stack](#5-technology-stack) | [11. Getting Started](#11-getting-started) | [17. Credits](#17-credits) |
| [6. Mobile App Development Concepts Used](#6-mobile-app-development-concepts-used) | [12. Firebase Setup](#12-firebase-setup) | |

---

## 1. Overview

**SYNAPSE X** is an Android application that helps citizens and road authorities find, report and track road damage. The phone camera and an on-device deep-learning model detect potholes and cracks in real time. Every detection is tagged with the GPS position, stored locally, and synchronised to the cloud so that other drivers can be warned and municipal staff can prioritise repairs.

The app is **offline-first**: detection, local storage and alerts work without internet, and data is synchronised automatically when a connection is available. The interface is available in **English and Urdu** (with right-to-left layout).

> [!WARNING]
> **Status: academic prototype.** The detection model is moderate in accuracy (mAP50 ≈ 0.40). The app is a decision-support demo and **must not** be used for real safety decisions.

<div align="right"><a href="#-table-of-contents">⬆ Back to top</a></div>

---

## 2. Key Features

| Area | What it does |
|---|---|
| 🤖 **AI Scanner** | Live camera preview, on-device YOLO11n detection of 5 road-damage classes, adjustable confidence, automatic save with GPS and a photo of the detection |
| 🗺️ **Hazard Map** | OpenStreetMap with risk-coloured pins, risk filters, "my location" button and an offline basic map |
| 🧭 **3D Digital Twin** | Perspective road view that places hazards ahead of you at their real GPS distance; tap a pin for details |
| 📝 **Citizen Reports** | Manual report with type, severity, note, photo (camera or gallery) and automatic GPS |
| 🛣️ **Safe Route & Hotspots** | Ranked danger areas (~1 km grid) and a route risk check on real roads using OSRM |
| 🔔 **Nearby Alerts** | Hazards within 1 km, "Slow down!" banner and vibration for high-risk hazards within 500 m, plus system notifications |
| 🏛️ **Authority Dashboard** | Role-based access, priority queue, status workflow (Open, In progress, Fixed), CSV export |
| 💬 **Ask SYNAPSE (chatbot)** | Gemini-powered assistant for road safety and app help, aware of a summary of the saved data |
| 📴 **Offline Mode** | Everything is stored on the device; reports are queued as "pending" and synced later |
| 🌐 **Bilingual UI** | English and Urdu with automatic right-to-left layout; language choice is remembered |
| 🔐 **Accounts** | Email/password and Google sign-in through Firebase Authentication |
| 🔗 **Sharing** | One-tap "Copy location link" (Google Maps link) for any hazard |

<div align="right"><a href="#-table-of-contents">⬆ Back to top</a></div>

---

## 3. Screens

> [!TIP]
> Add your screenshots to `docs/screenshots/` and update the paths below.

| Splash | Login | Dashboard | AI Scanner |
|:--:|:--:|:--:|:--:|
| `splash.png` | `login.png` | `dashboard.png` | `scanner.png` |

| Hazard Map | 3D Twin | Reports | Safe Route |
|:--:|:--:|:--:|:--:|
| `map.png` | `twin.png` | `reports.png` | `route.png` |

| Authority | Chatbot | Profile | Urdu UI |
|:--:|:--:|:--:|:--:|
| `authority.png` | `chat.png` | `profile.png` | `urdu.png` |

<div align="right"><a href="#-table-of-contents">⬆ Back to top</a></div>

---

## 4. System Architecture

```mermaid
flowchart LR
    subgraph Device["Android device (Flutter app)"]
        CAM[Camera stream] --> DET[TFLite detector<br/>YOLO11n]
        GPS[GPS / Geolocator] --> STATE
        DET --> STATE[AppState<br/>ChangeNotifier]
        UI[Screens / Widgets] <--> STATE
        STATE <--> PREFS[(SharedPreferences<br/>local storage)]
    end
    STATE <-->|sync queue| FS[(Cloud Firestore)]
    UI --> AUTH[Firebase Auth<br/>Email + Google]
    UI --> AI[Firebase AI Logic<br/>Gemini]
    UI --> OSRM[OSRM routing API]
    UI --> OSM[OpenStreetMap tiles]
    FS --> AUTHDASH[Authority dashboard]
```

### 🧩 Design principles

| Principle | Description |
|---|---|
| 📴 **Offline-first** | The local store is the source of truth for the UI; the cloud is synchronised in the background. |
| 🎯 **Single source of state** | One `AppState` (a `ChangeNotifier`) feeds every screen through `ListenableBuilder`. |
| 🛟 **Graceful degradation** | If the camera, GPS, internet or cloud is unavailable, the feature falls back to a simpler mode instead of crashing. |
| 🔒 **Privacy** | The chatbot receives only an aggregated data summary, never the user's name, e-mail or location. |

<div align="right"><a href="#-table-of-contents">⬆ Back to top</a></div>

---

## 5. Technology Stack

| Layer | Technology |
|---|---|
| **Framework** | Flutter (Dart 3, Material 3) |
| **Target platform** | Android (tested on Samsung SM-A107F, Android 11) |
| **On-device AI** | YOLO11n exported to TensorFlow Lite, run with `tflite_flutter` |
| **Camera and images** | `camera`, `image`, `image_picker` |
| **Location** | `geolocator` |
| **Local storage** | `shared_preferences`, `path_provider` |
| **Cloud** | Firebase Core, Authentication, Cloud Firestore, App Check |
| **Generative AI** | Firebase AI Logic (Gemini Developer API) via `firebase_ai` |
| **Maps and routing** | `flutter_map`, `latlong2`, OpenStreetMap tiles, OSRM HTTP API |
| **Notifications** | `flutter_local_notifications` |
| **Networking** | `http` |
| **Tooling** | `flutter_launcher_icons`, Gradle (Kotlin DSL) |

<div align="right"><a href="#-table-of-contents">⬆ Back to top</a></div>

---

## 6. Mobile App Development Concepts Used

This table maps the mobile-development concepts used in the project to the place where each one appears.

<details open>
<summary><b>📚 Show / hide all 32 concepts</b></summary>

<br/>

| # | Concept | How it is used in SYNAPSE X | Main files |
|:-:|---|---|---|
| 1 | **Widgets: Stateless and Stateful** | UI is built from widgets; screens with changing data (scanner, map, reports, twin) are `StatefulWidget`s | `lib/screens/*.dart` |
| 2 | **Material 3 theming** | White background, purple accent, reusable `PCard`, `RiskChip`, `SectionTitle` widgets | `theme.dart`, `widgets.dart` |
| 3 | **Navigation** | `Navigator.push`, `pushReplacement`, `pushAndRemoveUntil`; bottom `NavigationBar`; `TabBar`; modal bottom sheets and dialogs | `home.dart`, `login.dart`, `profile.dart`, `reports.dart` |
| 4 | **State management (ChangeNotifier)** | Global `appState` holds hazards, session and settings; screens rebuild with `ListenableBuilder` | `state.dart`, `i18n.dart` |
| 5 | **Local persistence: SharedPreferences** | Hazards (JSON list), login/offline flags, authority flag, chosen language, one-time cleanup flag | `state.dart`, `i18n.dart` |
| 6 | **JSON serialisation** | `Hazard.toJson` / `fromJson` for storage and Firestore documents | `state.dart` |
| 7 | **Offline-first and sync queue** | Reports saved offline are flagged `synced = false` ("pending") and uploaded by "Sync now" or on login | `state.dart`, `profile.dart` |
| 8 | **Firebase Authentication** | Email/password sign-up and sign-in; Google Sign-In; sign-out | `state.dart`, `login.dart` |
| 9 | **Cloud Firestore** | Collections `hazards`, `photos`, `authorities`; real-time listener pulls other users' hazards | `state.dart` |
| 10 | **Role-based access control** | Authority role granted by an administrator document `authorities/<uid>`, enforced by Firestore Security Rules | `state.dart`, `profile.dart`, Firestore rules |
| 11 | **Firebase App Check** | Protects the Gemini backend; debug provider used for the prototype | `main.dart` |
| 12 | **Generative AI (Firebase AI Logic)** | Chat with a system prompt, short history and live data summary; model fallback list; error handling | `chat.dart` |
| 13 | **On-device machine learning** | TFLite interpreter, YUV420 to RGB conversion, letterboxing, decoding of the `[1, 9, 8400]` output, filtering of overlapping boxes | `detector.dart`, `scanner.dart` |
| 14 | **Camera and image streams** | `CameraController`, `startImageStream`, frame throttling with a busy flag | `scanner.dart` |
| 15 | **Isolates / background work** | JPEG encoding of the detection photo with `compute()` so the UI stays smooth | `scanner.dart`, `photo.dart` |
| 16 | **GPS and runtime permissions** | Permission check and request, current position, speed and heading, fallback location when GPS is off | `state.dart`, `twin.dart` |
| 17 | **Geospatial maths** | Haversine distance, point-to-segment distance, bearing rotation, ~1 km grid clustering | `nearby_alerts.dart`, `safe_route.dart`, `twin.dart` |
| 18 | **Maps** | `flutter_map` with OpenStreetMap tiles, markers, polylines, camera fit to bounds | `map_screen.dart`, `safe_route.dart` |
| 19 | **REST API and HTTP** | OSRM route request, JSON parsing, timeout and fallback to a straight-line check | `safe_route.dart` |
| 20 | **Custom painting (CustomPainter)** | Perspective road and animated hazard markers (3D Twin), offline basic map, route strip | `twin.dart`, `map_screen.dart`, `safe_route.dart` |
| 21 | **Animations** | `AnimationController` (scan line, moving road dashes, pulsing markers), `AnimatedContainer`, `AnimatedSwitcher` | `scanner.dart`, `twin.dart`, `dashboard.dart`, `home.dart` |
| 22 | **Gestures** | `Dismissible` (swipe to delete), `GestureDetector` (tap on twin pins), `InteractiveViewer` (pinch/zoom basic map), `Slider` | `reports.dart`, `twin.dart`, `map_screen.dart` |
| 23 | **Forms and validation** | `Form`, `TextFormField` with validators for name, e-mail and password | `login.dart` |
| 24 | **Local notifications** | System notification channel, permission request, alerts for nearby and high-risk hazards and status updates | `notifications.dart`, `nearby_alerts.dart`, `state.dart` |
| 25 | **Haptics, clipboard** | `HapticFeedback` vibration for danger; `Clipboard` for CSV export and share link | `nearby_alerts.dart`, `authority.dart`, `share.dart` |
| 26 | **Localisation and RTL** | Lightweight `tr()` translation function, Urdu dictionary, `Directionality` switch, persisted language | `i18n.dart`, `main.dart` |
| 27 | **Widget lifecycle** | `initState` and `dispose` for controllers, timers, camera and detector | `scanner.dart`, `twin.dart`, `nearby_alerts.dart` |
| 28 | **Asynchronous programming** | `async`/`await`, `Future`, `Timer.periodic`, `Stream` (camera frames, Firestore snapshots) | `state.dart`, `scanner.dart`, `nearby_alerts.dart` |
| 29 | **Error handling** | `try`/`catch`, timeouts, user-friendly messages, fallbacks | across the app |
| 30 | **Assets and app icon** | Model and logo declared as assets; launcher icon generated with `flutter_launcher_icons` | `pubspec.yaml`, `assets/` |
| 31 | **Android configuration** | Manifest permissions, `google-services.json`, Gradle (Kotlin DSL), signing and build types | `android/` |
| 32 | **Dart 3 language features** | Records, pattern destructuring, switch expressions, null safety | `twin.dart`, `safe_route.dart` |

</details>

<div align="right"><a href="#-table-of-contents">⬆ Back to top</a></div>

---

## 7. AI Model

| Item | Value |
|---|---|
| **Architecture** | YOLO11n (single-stage object detector, about 2.6 M parameters) |
| **Classes (5)** | `longitudinal_crack`, `transverse_crack`, `alligator_crack`, `road_marking_wear`, `pothole` |
| **Input** | 640 × 640 RGB |
| **Output tensor** | `[1, 9, 8400]` (4 box values + 5 class scores) |
| **Training** | 70 epochs, batch 16, image size 640 (Ultralytics, Google Colab) |
| **Exported file** | `assets/models/best.tflite` (about 10 MB) |

### 📊 Dataset (India road-damage subset)

| Class | Train boxes | Validation boxes | Test boxes |
|---|---:|---:|---:|
| 🕳️ pothole | 2,236 | 506 | 445 |
| 🐊 alligator_crack | 1,428 | 307 | 286 |
| ↕️ longitudinal_crack | 1,103 | 223 | 229 |
| 🛣️ road_marking_wear | 969 | 202 | 201 |
| ↔️ transverse_crack | 50 | 11 | 7 |

### 📈 Results (validation, last epochs)

| Metric | Value |
|---|---|
| **mAP50** | ≈ 0.39 – 0.40 |
| **mAP50-95** | ≈ 0.18 |
| **Precision** | ≈ 0.46 – 0.53 |
| **Recall** | ≈ 0.36 – 0.40 |

> [!NOTE]
> **Honest interpretation:** accuracy is moderate. The `transverse_crack` class has very little data (50 training boxes), so it is the weakest class. The model misses part of the damage and produces some false alarms. Raising the confidence slider in the Scanner reduces false alarms at the cost of fewer detections.

### ⚖️ Risk rules (fixed, not learned)

| Risk level | Damage classes |
|:-:|---|
| 🔴 **High** | pothole, alligator crack |
| 🟠 **Medium** | transverse crack, longitudinal crack |
| 🟢 **Low** | road marking wear |

**Priority in the Authority dashboard** = `risk level × 10 + days open` (maximum 30).

<div align="right"><a href="#-table-of-contents">⬆ Back to top</a></div>

---

## 8. Data Model and Storage

### `Hazard` (local and cloud)

| Field | Meaning |
|---|---|
| `id`, `uid`, `by` | Identifier, owner account, display name |
| `type`, `risk` | Damage class and risk level |
| `lat`, `lng`, `place` | Location |
| `source`, `conf` | `AI Scan`, `Citizen` or `Community`; detection confidence |
| `note`, `time`, `status` | Free text, report time, `open` / `in_progress` / `fixed` |
| `synced`, `hasPhoto` | Pending-sync flag, photo flag |

### 🗄️ Where data lives

| Store | Content |
|---|---|
| `SharedPreferences` | Hazard list (JSON), session and offline flags, authority flag, language |
| Firestore `hazards` | Shared hazards of all users |
| Firestore `photos` | Detection photos as small (480 px) JPEG strings, so no paid Storage plan is needed |
| Firestore `authorities` | One document per approved authority account (`authorities/<uid>`) |

<div align="right"><a href="#-table-of-contents">⬆ Back to top</a></div>

---

## 9. Security

- 🔑 **Authentication required** for every Firestore read and write.
- 👤 **Ownership rules:** users can create, edit and delete only their own reports; they cannot change the status of their own report.
- 🏛️ **Authority role:** only accounts that have a document in `authorities/<uid>` (created by the administrator in the Firebase console) can change a hazard's status. This is enforced by Firestore Security Rules, not just by the app.
- ✅ **Data validation** in rules: allowed hazard types, risk range, coordinate range, note length.
- 🛡️ **App Check** is enforced for the AI backend. The prototype uses the *debug provider*; a production release should use Play Integrity.
- 🕵️ **Privacy of the chatbot:** only aggregated counts and top area names are sent to the model.

> [!CAUTION]
> Never commit `google-services.json`, keystores or App Check debug tokens to a public repository.

<div align="right"><a href="#-table-of-contents">⬆ Back to top</a></div>

---

## 10. Project Structure

```
synapse_x/
├── assets/
│   ├── models/best.tflite        # YOLO11n V2 model
│   └── icon/                     # logo and launcher icon sources
├── android/                      # Android project (Gradle Kotlin DSL)
│   └── app/google-services.json  # Firebase config (not committed)
├── lib/
│   ├── main.dart                 # app start, Firebase, App Check, language
│   ├── state.dart                # AppState: hazards, session, sync, authority
│   ├── i18n.dart                 # English/Urdu translation and language state
│   ├── detector.dart             # TFLite pre/post-processing
│   ├── photo.dart                # detection photo encoding and display
│   ├── notifications.dart        # local notifications
│   ├── share.dart                # share location link
│   ├── theme.dart                # Material 3 theme
│   ├── widgets.dart              # shared UI components
│   └── screens/
│       ├── splash.dart           login.dart       home.dart
│       ├── dashboard.dart        scanner.dart     map_screen.dart
│       ├── twin.dart             reports.dart     profile.dart
│       ├── safe_route.dart       nearby_alerts.dart
│       ├── authority.dart        chat.dart
├── pubspec.yaml
└── README.md
```

<div align="right"><a href="#-table-of-contents">⬆ Back to top</a></div>

---

## 11. Getting Started

### ✅ Prerequisites

- Flutter SDK (stable channel) and Android SDK
- An Android phone with USB debugging, or an emulator
- A Firebase project (see [Firebase Setup](#12-firebase-setup))
- JDK 17 or a JDK supported by your Android Studio

### ▶️ Run

```bash
git clone <your-repository-url>
cd synapse_x
flutter pub get
flutter devices
flutter run -d <device-id>            # debug build
flutter run --release -d <device-id>  # faster detection
```

### 📦 Build an APK

```bash
flutter build apk --release
# output: build/app/outputs/flutter-apk/app-release.apk
```

### 🎬 Quick demo flow

1. Open the app and tap **Continue in Offline Mode** (or sign in).
2. **Scan** tab: start scanning and point the camera at a road photo; confident detections are saved with GPS.
3. **Reports** tab: report a hazard with a photo.
4. **Map** and **3D Twin** tabs: see the saved hazards.
5. **Dashboard → Safe Route & Hotspots**: check a route.
6. **Profile**: switch to Urdu, toggle offline mode and sync.
7. **Dashboard → Ask SYNAPSE**: ask the chatbot (needs internet and sign-in).

<div align="right"><a href="#-table-of-contents">⬆ Back to top</a></div>

---

## 12. Firebase Setup

1. Create a Firebase project and add an **Android app** with package name `com.example.synapse_x`.
2. Download `google-services.json` and place it in `android/app/`.
3. Add your debug and release **SHA-1 / SHA-256** fingerprints (needed for Google Sign-In).
4. Enable **Authentication** with Email/Password and Google.
5. Create a **Cloud Firestore** database and publish the security rules (hazards, photos, authorities).
6. Open **AI Services → AI Logic** and enable the Gemini Developer API (free tier available).
7. **App Check:** if it is enforced for AI Logic, run a debug build, copy the debug token from Logcat (search `FirebaseAppCheck`) and add it under **App Check → Apps → Manage debug tokens**.
8. **Make an authority account:** copy the user's UID from *Authentication → Users* and create a Firestore document `authorities/<uid>` with any field, for example `role: "authority"`.

<div align="right"><a href="#-table-of-contents">⬆ Back to top</a></div>

---

## 13. Build Notes and Troubleshooting

Problems met on Windows with a recent Android Gradle Plugin, and how they were solved:

| Problem | Solution |
|---|---|
| Kotlin incremental cache error when project and pub cache are on different drives | `kotlin.incremental=false` in `android/gradle.properties` |
| `camera` plugin build error with the newest version | Use `camera: ^0.10.6` |
| Java target mismatch in `tflite_flutter` | `kotlin.jvm.target.validation.mode=warning` |
| Duplicate `org.tensorflow.lite` namespace | Exclude the extra TensorFlow Lite artifacts in `android/build.gradle.kts` (keep the core runtime) |
| Old `compileSdk` inside a plugin | Raise `compileSdkVersion` of the plugin in the pub cache |
| `No such host is known` during release build | Change DNS (8.8.8.8 / 8.8.4.4) or use a hotspot, then `flutter precache --android` |
| Gradle daemon crash | Lower memory: `org.gradle.jvmargs=-Xmx3G -XX:MaxMetaspaceSize=1G` and run `gradlew --stop` |
| Chatbot says App Check token is invalid | Register the debug token or set the backend to *unenforced* |
| Phone not listed by `flutter devices` | Re-plug, set USB mode to File transfer, revoke and re-allow USB debugging |

<div align="right"><a href="#-table-of-contents">⬆ Back to top</a></div>

---

## 14. Permissions

| Permission | Why |
|---|---|
| `INTERNET` | Firebase, map tiles, routing, chatbot |
| `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION` | Attach GPS to reports, nearby alerts, 3D Twin |
| `CAMERA` | Live scanning and taking report photos |
| `POST_NOTIFICATIONS` | Hazard alerts on Android 13 and above |

<div align="right"><a href="#-table-of-contents">⬆ Back to top</a></div>

---

## 15. Limitations

- ⚠️ **Model accuracy is moderate** (mAP50 ≈ 0.40); transverse cracks are weak because of very little training data.
- 🧪 The app is a **prototype**; it is not a certified safety system.
- 🔔 **Notifications** work while the app process is alive or recently used; true background push needs a server (Cloud Functions, paid plan).
- 💬 The **chatbot** needs internet, depends on the free-tier limits of the Gemini API. App Check uses a debug token, so it works only on registered devices.
- 🗺️ **Map tiles and routing** use free public servers (OpenStreetMap, OSRM) suitable for demos, not heavy traffic.
- 🧭 The **3D Twin** is a visual illustration built from GPS distance and direction; GPS error (about 5 to 15 m) moves pins slightly.
- 📏 Risk levels are **fixed rules**.
- 🤖 Only **Android** has been tested.

<div align="right"><a href="#-table-of-contents">⬆ Back to top</a></div>

---

## 16. Future Work

- [ ] Train **V3** with more and better-labelled images, especially transverse cracks; evaluate a larger model.
- [ ] **Predictive maintenance:** forecast where damage will appear using time series and weather data.
- [ ] **Server push notifications** with Cloud Functions; background location.
- [ ] Production **App Check** with Play Integrity; stricter role management with custom claims.
- [ ] Navigation integration (turn-by-turn avoidance of high-risk roads).
- [ ] iOS build, tablet layouts and more languages.
- [ ] Automated tests (unit, widget and integration) and CI.

<div align="right"><a href="#-table-of-contents">⬆ Back to top</a></div>

---

## 17. Credits

| | |
|---|---|
| 👩‍💻 **Author** | Areeba Shehzadi · 242201007 · BSCS 5A, KICSIT |
| 🧠 **Detection model** | YOLO11 by Ultralytics, trained on an India road-damage subset |
| 🗺️ **Maps and routing** | © OpenStreetMap contributors · OSRM public demo server |
| ☁️ **Cloud and AI services** | Firebase and Google Gemini |

---

<div align="center">

**SYNAPSE X** · *Detect. Predict. Protect.*

Made with 💜 using Flutter

</div>

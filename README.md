
<div align="center">

<img src="assets/icon/logo.png" alt="SYNAPSE X logo" width="120"/>

# 🚧 SYNAPSE X

### AI-Powered Road Intelligence Platform

**`Detect.`** · **`Predict.`** · **`Protect.`**

*Making Roads Smarter. Making Journeys Safer.*

![Flutter](https://img.shields.io/badge/Flutter-Dart%203-02569B?style=for-the-badge&logo=flutter&logoColor=white)
![TensorFlow Lite](https://img.shields.io/badge/TensorFlow%20Lite-YOLO11n-FF6F00?style=for-the-badge&logo=tensorflow&logoColor=white)
![Firebase](https://img.shields.io/badge/Firebase-Auth%20%7C%20Firestore-FFCA28?style=for-the-badge&logo=firebase&logoColor=black)
![Gemini](https://img.shields.io/badge/Google-Gemini-8E75B2?style=for-the-badge&logo=googlegemini&logoColor=white)

![Platform](https://img.shields.io/badge/Platform-Android-3DDC84?style=flat-square&logo=android&logoColor=white)
![Voice](https://img.shields.io/badge/Voice-Input%20%26%20Output-blueviolet?style=flat-square)
![Offline](https://img.shields.io/badge/Offline-Rule--Based%20Chatbot-success?style=flat-square)
![Status](https://img.shields.io/badge/Status-Academic%20Prototype-orange?style=flat-square)

</div>

---

## 📑 Table of Contents

- [1. Overview](#1-overview)
- [2. Key Features](#2-key-features)
- [3. Screens](#3-screens)
- [4. System Architecture](#4-system-architecture)
- [5. Technology Stack](#5-technology-stack)
- [6. Mobile App Development Concepts](#6-mobile-app-development-concepts)
- [7. AI Model](#7-ai-model)
- [8. Data Model and Storage](#8-data-model-and-storage)
- [9. Security](#9-security)
- [10. Project Structure](#10-project-structure)
- [11. Getting Started](#11-getting-started)
- [12. Firebase Setup](#12-firebase-setup)
- [13. Build Notes](#13-build-notes)
- [14. Permissions](#14-permissions)
- [15. Limitations](#15-limitations)
- [16. Future Work](#16-future-work)
- [17. Credits](#17-credits)

---

## 1. Overview

**SYNAPSE X** is an AI-powered Android road monitoring and safety application developed using Flutter.

It uses smartphone cameras, GPS and an on-device deep learning model to identify road damage such as potholes and cracks.

The application allows citizens to report road hazards, view nearby dangerous locations, receive alerts and share information with other users.

SYNAPSE X follows an offline-first approach for its core road monitoring and reporting features.

It also provides an intelligent chatbot with online Gemini integration and an offline rule-based assistant.

---

## 2. Key Features

| Feature | Description |
|---|---|
| 🤖 AI Scanner | Detects road damage using YOLO11n and TensorFlow Lite. |
| 🗺️ Hazard Map | Displays reported road hazards using OpenStreetMap. |
| 🧭 3D Digital Twin | Visualizes road hazards according to their GPS distance and direction. |
| 📝 Citizen Reports | Allows users to manually report road damage with photos and GPS location. |
| 🛣️ Safe Route | Checks road risk and identifies dangerous areas. |
| 🔔 Nearby Alerts | Warns users about nearby road hazards. |
| 🏛️ Authority Dashboard | Provides authority users with hazard management and status updates. |
| 💬 Ask SYNAPSE | AI chatbot for road safety and application-related questions. |
| 📴 Offline Chatbot | Provides predefined road safety answers without internet using a rule-based assistant. |
| 🎤 Voice Input | Allows users to speak questions using the microphone. |
| 🔊 Voice Output | Reads chatbot responses aloud using text-to-speech. |
| 👤 Profile Customization | Allows users to edit their display name and profile picture. |
| 📷 Camera & Gallery | Supports selecting profile pictures through camera or gallery. |
| 💾 Persistent Settings | Saves supported profile information locally. |
| 🌐 Bilingual UI | Supports English and Urdu interfaces. |
| 🔐 Authentication | Supports Firebase email/password and Google sign-in. |
| 🔗 Location Sharing | Allows users to copy and share hazard location links. |

---

## 3. Screens

Add actual application screenshots inside `docs/screenshots/`.

| Splash | Login | Dashboard | AI Scanner |
|---|---|---|---|
| ![](docs/screenshots/splash.png) | ![](docs/screenshots/login.png) | ![](docs/screenshots/dashboard.png) | ![](docs/screenshots/scanner.png) |

| Hazard Map | 3D Twin | Reports | Safe Route |
|---|---|---|---|
| ![](docs/screenshots/map.png) | ![](docs/screenshots/twin.png) | ![](docs/screenshots/reports.png) | ![](docs/screenshots/route.png) |

| Authority | Chatbot | Profile | Voice Chat |
|---|---|---|---|
| ![](docs/screenshots/authority.png) | ![](docs/screenshots/chat.png) | ![](docs/screenshots/profile.png) | ![](docs/screenshots/voice.png) |

---

## 4. System Architecture

```mermaid
flowchart TD
    A[Android Application] --> B[Flutter UI]

    B --> C[AI Road Scanner]
    B --> D[GPS Location]
    B --> E[Chatbot]
    B --> F[Profile]

    C --> G[YOLO11n TFLite Model]
    G --> H[Hazard Detection]

    H --> I[Local Storage]
    D --> I

    I --> J[Cloud Firestore]

    E --> K{Internet Available?}
    K -->|Yes| L[Gemini AI]
    K -->|No| M[Offline Rule-Based Assistant]

    E --> N[Speech-to-Text]
    E --> O[Text-to-Speech]

    F --> P[Name and Profile Photo]
    P --> I
```

### Design Principles

- **Offline-first:** Core features continue working without internet.
- **Single source of state:** AppState manages shared application data.
- **Graceful degradation:** Features use simpler alternatives when services are unavailable.
- **Privacy:** Chatbot receives an aggregated data summary rather than unnecessary personal information.

---

## 5. Technology Stack

| Layer | Technology |
|---|---|
| Framework | Flutter, Dart 3 |
| UI | Material 3 |
| AI Detection | YOLO11n |
| Machine Learning | TensorFlow Lite |
| Chatbot Online | Firebase AI Logic, Gemini |
| Chatbot Offline | Custom Rule-Based Assistant |
| Speech Recognition | speech_to_text |
| Text-to-Speech | flutter_tts |
| Camera | camera |
| Image Selection | image_picker |
| Location | geolocator |
| Local Storage | SharedPreferences, path_provider |
| Cloud Database | Firebase Cloud Firestore |
| Authentication | Firebase Authentication |
| Maps | flutter_map, OpenStreetMap |
| Routing | OSRM |
| Notifications | flutter_local_notifications |
| Networking | http |

---

## 6. Mobile App Development Concepts

| # | Concept | Implementation |
|---|---|---|
| 1 | Stateless and Stateful Widgets | Application UI |
| 2 | Material 3 Theming | Consistent application design |
| 3 | Navigation | Screen navigation and bottom navigation |
| 4 | State Management | ChangeNotifier |
| 5 | SharedPreferences | Local data persistence |
| 6 | JSON Serialization | Hazard data storage |
| 7 | Offline-first Architecture | Local reports and synchronization |
| 8 | Firebase Authentication | User login and registration |
| 9 | Cloud Firestore | Cloud database |
| 10 | Role-Based Access | Authority dashboard |
| 11 | Firebase App Check | Backend protection |
| 12 | Generative AI | Gemini chatbot |
| 13 | Machine Learning | TensorFlow Lite detection |
| 14 | Camera Integration | Live road scanning |
| 15 | Asynchronous Programming | Futures and Streams |
| 16 | GPS Integration | Hazard coordinates |
| 17 | Geospatial Mathematics | Distance and direction |
| 18 | Maps Integration | OpenStreetMap |
| 19 | REST API | OSRM routing |
| 20 | Custom Painting | 3D Digital Twin |
| 21 | Animations | Animated UI components |
| 22 | Gestures | Tap, swipe and zoom |
| 23 | Forms and Validation | User input validation |
| 24 | Notifications | Nearby hazard alerts |
| 25 | Clipboard | Location sharing |
| 26 | Localization | English and Urdu |
| 27 | Widget Lifecycle | initState and dispose |
| 28 | Error Handling | try/catch |
| 29 | Speech Recognition | Voice input |
| 30 | Text-to-Speech | Voice output |
| 31 | Rule-Based Chatbot | Offline responses |
| 32 | Image Picker | Profile pictures |
| 33 | Persistent Profile Data | Saved display name and settings |
| 34 | Android Configuration | Permissions and Gradle |
| 35 | Dart 3 Features | Null safety and modern syntax |

---

## 7. AI Model

| Item | Value |
|---|---|
| Architecture | YOLO11n |
| Framework | TensorFlow Lite |
| Input Size | 640 × 640 RGB |
| Model File | assets/models/best.tflite |
| Detection Type | Road Damage Detection |

### Detection Classes

1. Pothole
2. Alligator Crack
3. Longitudinal Crack
4. Transverse Crack
5. Road Marking Wear

### Risk Classification

| Risk | Damage Type |
|---|---|
| 🔴 High | Pothole, Alligator Crack |
| 🟠 Medium | Transverse Crack, Longitudinal Crack |
| 🟢 Low | Road Marking Wear |

---

## 8. Data Model and Storage

### Hazard Information

| Field | Description |
|---|---|
| id | Unique hazard identifier |
| uid | User identifier |
| type | Road damage type |
| risk | Risk level |
| lat | Latitude |
| lng | Longitude |
| place | Location name |
| source | AI Scan or Citizen Report |
| note | Additional description |
| time | Report timestamp |
| status | Open, In Progress or Fixed |
| synced | Cloud synchronization status |

### Storage

| Storage | Purpose |
|---|---|
| SharedPreferences | Local settings and hazard information |
| Cloud Firestore | Shared hazard records |
| Firebase Authentication | User accounts |
| Local Device Storage | Profile photo and local information |

---

## 9. Security

- Firebase Authentication protects user accounts.
- Firestore Security Rules control database access.
- Users should only modify their own reports.
- Authority permissions are managed through authorized accounts.
- App Check helps protect Firebase services.
- Chatbot data should be limited to the information required for answering questions.

**Important:** Never upload `google-services.json`, private keys or authentication secrets to a public repository.

---

## 10. Project Structure

```text
synapse_x/
│
├── assets/
│   ├── models/
│   │   └── best.tflite
│   └── icon/
│
├── android/
│   └── app/
│       └── google-services.json
│
├── lib/
│   ├── main.dart
│   ├── state.dart
│   ├── i18n.dart
│   ├── detector.dart
│   ├── offline_bot.dart
│   ├── notifications.dart
│   ├── theme.dart
│   ├── widgets.dart
│   │
│   └── screens/
│       ├── dashboard.dart
│       ├── scanner.dart
│       ├── map_screen.dart
│       ├── twin.dart
│       ├── reports.dart
│       ├── profile.dart
│       ├── nearby_alerts.dart
│       ├── authority.dart
│       └── chat.dart
│
├── pubspec.yaml
└── README.md
```

---

## 11. Getting Started

### Prerequisites

- Flutter SDK
- Dart SDK
- Android Studio
- VS Code
- Android device or emulator
- Firebase project

### Installation

```bash
git clone https://github.com/AreebaShehzadi614/synapse_x.git

cd synapse_x

flutter pub get

flutter devices

flutter run
```

### Build APK

```bash
flutter build apk --release
```

APK output:

```text
build/app/outputs/flutter-apk/app-release.apk
```

### Application Demo Flow

1. Open SYNAPSE X.
2. Sign in or continue in offline mode.
3. Open the AI Scanner to detect road damage.
4. Submit a citizen road-damage report.
5. View hazards on the map.
6. Explore the 3D Digital Twin.
7. Check Safe Route and nearby alerts.
8. Open Profile to edit your display name and profile picture.
9. Open Ask SYNAPSE and ask a road safety question.
10. Use the microphone to ask questions through voice input.
11. Use the speaker button to listen to chatbot responses.
12. Disable internet to test the offline rule-based chatbot.

---

## 12. Firebase Setup

1. Create a Firebase project.
2. Register your Android application.
3. Add `google-services.json` inside `android/app/`.
4. Enable Email/Password Authentication.
5. Enable Google Authentication if configured.
6. Create a Cloud Firestore database.
7. Configure the required Firestore Security Rules.
8. Enable Firebase AI Logic and configure Gemini.
9. Configure Firebase App Check.

---

## 13. Build Notes

| Problem | Possible Solution |
|---|---|
| Flutter packages not resolving | Run `flutter pub get` |
| Device not detected | Enable USB debugging |
| Gradle build error | Check Android Gradle and Java compatibility |
| Firebase connection error | Verify Firebase configuration |
| Camera permission error | Check AndroidManifest.xml |
| Microphone permission error | Check microphone permission and runtime access |
| Voice recognition unavailable | Check device speech recognition service |
| TTS voice unavailable | Check installed Android text-to-speech engine |

---

## 14. Permissions

| Permission | Purpose |
|---|---|
| INTERNET | Firebase, Gemini, maps and routing |
| ACCESS_FINE_LOCATION | Accurate GPS |
| ACCESS_COARSE_LOCATION | Approximate GPS |
| CAMERA | Road scanning and profile photos |
| POST_NOTIFICATIONS | Hazard notifications |
| RECORD_AUDIO | Microphone-based voice input |

---

## 15. Limitations

- The application is an academic prototype, not a certified road safety system.
- Detection accuracy depends on lighting, road conditions and camera quality.
- Gemini chatbot requires internet connectivity.
- Offline chatbot uses predefined rule-based responses and has limited conversational ability.
- Offline speech recognition depends on device support and installed language packs.
- Urdu voice availability depends on the installed speech and TTS services.
- Profile photos are stored locally and are not automatically synchronized between devices.
- Online map tiles and routing require internet access.
- GPS accuracy can vary depending on the environment.

---

## 16. Future Work

- AI-based predictive road maintenance.
- Improved road damage detection accuracy.
- Advanced offline conversational assistant.
- More offline speech recognition languages.
- Background hazard notifications.
- Turn-by-turn safe navigation.
- Improved authority dashboard.
- iOS support.
- Advanced analytics and reporting.

---

## 17. Credits

| Contribution | Technology / Source |
|---|---|
| Application Development | Flutter and Dart |
| AI Detection | YOLO11n and TensorFlow Lite |
| Generative AI | Google Gemini |
| Backend Services | Firebase |
| Maps | OpenStreetMap Contributors |
| Routing | OSRM |
| Voice Services | Speech-to-Text and Text-to-Speech packages |

---

<div align="center">

# 🚧 SYNAPSE X

**Detect. Predict. Protect.**

*Making Roads Smarter. Making Journeys Safer.*

Made with 💜 using Flutter

</div>

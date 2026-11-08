# ⬛ DotBox — Strategic Dots & Boxes Mobile Game

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.x-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Supabase](https://img.shields.io/badge/Supabase-Realtime-3ECF8E?logo=supabase&logoColor=white)](https://supabase.com)
[![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20iOS-brightgreen)](#)
[![License](https://img.shields.io/badge/License-MIT-blue.svg)](#)

A modern, production-grade native mobile implementation of the classic **Dots and Boxes** game built with Flutter. Engineered with a clean Studio Light design system, intelligent multi-tier AI, zero-asset synthesized audio, and real-time multiplayer synchronization via Supabase.

---

## 📱 App Output Screens

Screenshots captured from the running application:

| 🚀 Splash Screen | 🏠 Home Screen | 🎮 Gameplay Screen |
| :---: | :---: | :---: |
| <img src="lib/Output%20Screens/Splash%20Screen.png" width="230" alt="Splash Screen" /> | <img src="lib/Output%20Screens/Home%20Screen.png" width="230" alt="Home Screen" /> | <img src="lib/Output%20Screens/Gameplay%20screen.png" width="230" alt="Gameplay Screen" /> |

| 📖 How to Play Rules | ⚙️ Settings & Preferences |
| :---: | :---: |
| <img src="lib/Output%20Screens/How%20to%20play%20Card.png" width="240" alt="How to Play" /> | <img src="lib/Output%20Screens/Setting%20screen.png" width="240" alt="Settings Screen" /> |

---

## ⚡ Key Features

| Feature | Description | Status | Implementation |
| :--- | :--- | :---: | :--- |
| **Game Modes** | Play vs AI, local 2-Player Pass & Play, and Online Multiplayer. | ✅ Live | State-driven match coordinator |
| **Tactical AI Engine** | 3 distinct difficulties: *Casual* (random), *Tactical* (greedy), and *Master* (chain-avoidance minimax). | ✅ Live | `AiEngine` heuristic evaluation |
| **Who Moves First** | Interactive pre-match selection card (Player 1, AI / Player 2, or 50/50 Coin Toss). | ✅ Live | Animated bottom/dialog prompt |
| **Online Multiplayer** | 4-digit room code join/host matching with turn synchronization and disconnect handling. | ✅ Live | `Supabase Realtime Broadcast` |
| **Synthesized Audio** | Zero external audio asset dependencies. Synthesizes 44.1kHz mono PCM WAV byte headers directly in RAM. | ✅ Live | `SoundService` + `audioplayers` |
| **Interactive Board** | Gesture-driven touch hit testing with 28px hit radius, dotted unclaimed edges, and capture animations. | ✅ Live | Flutter `CustomPainter` |
| **Turn Timer** | Optional turn timer (15s, 30s, or Off) with tick warnings in the last 5 seconds. | ✅ Live | Periodic timer stream |
| **Studio Light Theme** | Clean slate palette (`#F8FAFC`, `#0F172A`), Sky Blue (`#0284C7`), Bright Red (`#EF4444`), zero dark-mode slop. | ✅ Live | `AppTheme` design system |
| **Persistence** | Remembers player names, initials, timer duration, audio mute states, and cloud credentials. | ✅ Live | `SharedPreferences` |

---

## 🛠️ Tech Stack & Architecture

- **Framework**: [Flutter](https://flutter.dev) (Dart 3)
- **Backend / Realtime**: [Supabase Flutter](https://pub.dev/packages/supabase_flutter)
- **Audio & Haptics**: [audioplayers](https://pub.dev/packages/audioplayers) (In-memory PCM WAV generation) + `HapticFeedback`
- **Typography**: [google_fonts](https://pub.dev/packages/google_fonts) (`Plus Jakarta Sans`)
- **Animations**: [lottie](https://pub.dev/packages/lottie) & [confetti](https://pub.dev/packages/confetti)
- **Local Storage**: [shared_preferences](https://pub.dev/packages/shared_preferences)

```
lib/
├── assets/                  # Lottie animations & vector assets
├── constants/               # Studio Light theme & layout tokens
├── models/                  # Line, Box, GameState, Player models
├── Output Screens/          # High-resolution output screen captures
├── screens/
│   ├── splash_screen.dart           # Animated vector logo intro
│   ├── onboarding_name_screen.dart  # First-time player name onboarding
│   ├── home_screen.dart             # Mode selection & board size selector
│   └── game_screen.dart             # Interactive board, turn banner, & match logic
├── services/
│   ├── ai_engine.dart               # Heuristic AI algorithm
│   ├── settings_service.dart        # Local preferences persistence
│   ├── sound_service.dart           # Synthesized WAV audio engine
│   └── supabase_service.dart        # Realtime multiplayer sync
└── widgets/
    ├── dotbox_logo.dart             # CustomPainter scalable vector logo
    ├── post_match_dialog.dart       # Victory confetti & scorecard dialog
    ├── rules_dialog.dart            # Quick rules modal sheet
    └── settings_sheet.dart          # Turn timer, sound, & cloud config
```

---

## 🚀 Getting Started

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (`^3.13.0` or higher)
- Android Studio / VS Code with Flutter extension
- Physical device or emulator

### Installation & Run

1. **Clone the repository**:
   ```bash
   git clone https://github.com/marufhossain19/dotbox.git
   cd dotbox
   ```

2. **Install dependencies**:
   ```bash
   flutter pub get
   ```

3. **Run the app**:
   ```bash
   flutter run
   ```

4. **Build Release APK**:
   ```bash
   flutter build apk --release
   ```

---

## 📄 License
This project is licensed under the [MIT License](LICENSE).

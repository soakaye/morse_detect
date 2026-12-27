# Morse Signal Detector (`morse_detect`)

A standalone, cross-platform native application built with **Flutter (Dart)** that extracts narrowband Morse code signals from **audio files** or **audio/media URLs** and renders both the **surrounding signal waveform** and the **decoded International and Japanese Wabun Morse code** on screen.

Supported target platforms: **Android**, **iOS**, **macOS**, **Windows**, and **Linux** (single codebase, no web server and no Python runtime required).

---

## Features

- **Flexible Audio Input**
  - **Local Audio Files**: Pure-Dart decoder for WAV (8/16/24/32-bit PCM, 32-bit IEEE float, mono or multi-channel), plus native OS audio decoders for MP3, M4A/AAC, OGG, FLAC, and WebM (AVFoundation on iOS/macOS, `MediaExtractor`/`MediaCodec` on Android, Windows Media Foundation on Windows, and optional `ffmpeg` CLI fallback on Linux).
  - **Audio & Media URLs**: Direct HTTP/HTTPS audio download with size and timeout safeguards, plus pure-Dart YouTube audio stream resolution (`youtube_explode_dart`).
  - **Optional Clip Bounds**: Specify clip start time and clip duration before analysis for long recordings.
- **Pure-Dart Digital Signal Processing (Background `Isolate`)**
  - FFT-based automatic carrier frequency detection (`300 Hz – 4000 Hz`, with manual override).
  - Automatic Morse burst localization with configurable leading/trailing surrounding waveform context margin (`default 0.5 s`), plus manual window override.
  - Zero-phase 4th-order Butterworth bandpass filtering (`filtfilt` via stable bilinear second-order sections) at `±65 Hz` (envelope) and `±180 Hz` (isolated playback audio).
  - Exact FFT Hilbert analytic envelope with `4 ms` moving-average smoothing.
  - STFT power spectrogram (`nperseg=512`, `noverlap=480`) rendered with a perceptual Magma colormap and carrier indicator line.
  - Adaptive WPM dot/dash/character-gap/word-gap clustering alongside full manual threshold overrides and instant cached re-analysis.
- **Surrounding Waveform & Decoded Output UI**
  - Three time-synchronized HiDPI `CustomPainter` charts: **Surrounding Raw Waveform** (with detected Morse span highlight), **Spectrogram**, and **Bandpass Envelope** (with detection threshold line and color-coded dot/dash annotations).
  - Synchronized hover crosshair and live playback cursor for both the **Original Surrounding Clip** and the **Isolated Morse Audio**.
  - **International Morse** (grouped and joined) and **Japanese Wabun Morse** (composed katakana with dakuten/handakuten diacritic merging, raw symbol-by-symbol Wabun, and joined lookup).
  - Collapsible per-pulse timing table, copy-to-clipboard buttons, isolated WAV export, and JSON report export.

---

## Project Architecture

```text
lib/
├── main.dart                                # Root Material 3 application
├── constants/                               # All named numeric, string, chart, and Morse table constants
│   ├── app_constants.dart
│   ├── audio_constants.dart
│   ├── chart_constants.dart
│   ├── math_constants.dart
│   ├── morse_tables.dart                    # International + Wabun katakana & diacritic maps
│   ├── signal_constants.dart
│   └── ui_strings.dart
├── models/                                  # Immutable domain & plot DTOs
├── services/
│   ├── audio/                               # Pure-Dart WAV codec, native decoder bridge, file/URL loader, player
│   ├── dsp/                                 # FFT, Butterworth SOS filtfilt, Hilbert envelope, STFT spectrogram
│   ├── morse/                               # Adaptive/manual pulse extractor & International/Wabun decoder
│   └── analysis_pipeline.dart               # Background Isolate orchestrator
└── ui/
    ├── theme/app_theme.dart                 # Dark & light Material 3 themes
    ├── screens/home_screen.dart             # Responsive desktop/mobile workbench
    └── widgets/                             # CustomPainter charts, results card, input & parameter panels
```

Native compressed audio decoding MethodChannel handlers (`com.soakaye.morse_detect/audio_decoder`) live in:
- Android: `android/app/src/main/kotlin/com/soakaye/morse_detect/MainActivity.kt`
- iOS: `ios/Runner/AppDelegate.swift`
- macOS: `macos/Runner/MainFlutterWindow.swift`
- Windows: `windows/runner/audio_decoder_channel.cpp`

---

## Coding Standards

1. **English-Only Source & Documentation**: All identifiers, comments, UI text, error messages, tests, and docs are in English. Japanese katakana characters exist solely as domain output values inside `lib/constants/morse_tables.dart`.
2. **Zero Magic Numbers or Inline Literals (Except `0` and `""`)**: All numeric and string constants outside `0`, `0.0`, and empty string `''` are centralized under `lib/constants/`.
3. **Automated AST Verification**: `test/coding_standards_test.dart` parses every `.dart` file in `lib/` with `package:analyzer` and fails if any non-exempt literal or non-English text is introduced.

---

## Prerequisites & Setup

- [Flutter SDK](https://docs.flutter.dev/get-started/install) (`>= 3.47` / Dart `>= 3.14`)
- Target platform toolchains as needed:
  - **Android**: Android Studio / Android SDK
  - **iOS / macOS**: macOS with Xcode & CocoaPods
  - **Windows**: Visual Studio with Desktop Development with C++
  - **Linux**: GTK3 development headers (and optional `ffmpeg` for non-WAV files)

Install dependencies:

```bash
flutter pub get
```

---

## Running & Building

Run locally on any connected desktop or mobile target:

```bash
flutter run -d macos      # macOS
flutter run -d windows    # Windows
flutter run -d android    # Android device/emulator
flutter run -d ios        # iOS device/simulator
flutter run -d linux      # Linux desktop
```

Build standalone release packages:

```bash
flutter build apk --release        # Android APK
flutter build appbundle --release  # Android AAB
flutter build ios --release        # iOS
flutter build macos --release      # macOS .app
flutter build windows --release    # Windows .exe
flutter build linux --release      # Linux executable
```

---

## Testing & Verification

Run static analysis and the full automated test suite (including DSP accuracy, WAV codec, International/Wabun decoding, widget rendering, and AST coding-standards enforcement):

```bash
dart analyze --fatal-infos
flutter test
```

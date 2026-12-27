# Morse Signal Detector (`morse_detect`)

A standalone, cross-platform native application built with **Flutter (Dart)** for detecting, expanding, encoding, transmitting, and conversing in **International Morse** and **Japanese Wabun Morse**.

Supported target platforms: **Android**, **iOS**, **macOS**, **Windows**, **Linux**, and **Web**.

---

## Features (4-Tab Workbench)

### 1. Analyze
- **Audio Input**: Local files (pure-Dart WAV decoder for 8/16/24/32-bit PCM & 32-bit IEEE float, OS native codecs on mobile/desktop, and browser Web Audio API on web for MP3/M4A/AAC/OGG/FLAC/WebM/Opus), direct HTTP/HTTPS audio URLs (CORS-enabled on web), YouTube media URLs (native builds), and built-in demo synthesis.
- **DSP Engine (Background Isolate)**: FFT carrier detection, auto-region crop with configurable surrounding context margin, zero-phase 4th-order Butterworth bandpass filtering (`filtfilt`), FFT Hilbert envelope, STFT Magma spectrogram, and adaptive WPM / manual threshold pulse extraction.
- **Expanded Sentences & Annotations**: Automatically expands CW Q-codes and English/Japanese abbreviations into readable sentences alongside inline expansion chips (for example, `TNX -> thank you`).
- **Synchronized Visualizations**: Raw surrounding waveform, spectrogram, and bandpass envelope with hover crosshair, live playhead, playback of original surrounding and isolated Morse clips, WAV export, and JSON report export.

### 2. Transmit
- **Bidirectional Text-to-CW Encoding**: Enter English text or Japanese Hiragana/Katakana (with automatic Hiragana-to-Katakana conversion, small-kana normalization, and dakuten/handakuten decomposition).
- **Auto-Abbreviate Toggle**: Optional longest-phrase-first compression into standard CW abbreviations before encoding.
- **CW Tone + Glowing Signal Lamp**: Configurable carrier frequency (`300-2000 Hz`) and speed (`5-40 WPM`), raised-cosine ramped sine-wave audio playback synchronized with an animated visual lamp, and 16-bit mono WAV export.

### 3. Conversation (QSO)
- **English / Japanese Switch**: Toggle language mode for both incoming decoding/expansion and outgoing encoding/transmission.
- **Hybrid Microphone RX & File RX**: Start/stop live PCM16 microphone capture with a real-time RMS level meter and optional automatic silence-timeout commit (`1.8 s` after detected tone onset), or import an audio file directly into the chat timeline.
- **Interactive Chat Timeline**: Displays Morse patterns, decoded/raw CW text, expanded natural sentences, expansion chips, audio replay, and an **Inspect Waveform** button that opens the received signal inside the Analyze tab.
- **Bidirectional Multilingual Translation (Free, Offline-First on Mobile)**: Select your language (`Translation: Off` or 15 major languages) in the Conversation toolbar while keeping the Morse side in English (International) or Japanese (Wabun).
  - **Android & iOS**: Uses on-device Google ML Kit Translation strictly for language models you explicitly download in **Offline Models** (~30 MB each; no automatic downloads).
  - **Desktop, Web & Non-Downloaded Mobile Languages**: Routes to free, API-key-free REST endpoints (Google Translate free endpoint primary with `dt=rm` romanization, MyMemory official free API fallback).
  - **RX Auto-Translate & TX Preview / Auto-Send**: Received messages translate automatically with engine badges and inline retry on failure. Outgoing messages default to an editable **Translate** preview before **Send TX**, with an optional **Auto-send translated TX** toggle.
  - **Wabun Romaji-to-Katakana Conversion**: Translating into Japanese Wabun converts Kanji readings from Google `dt=rm` into Katakana using a pure-Dart Hepburn/Kunrei converter, and pauses with an inline warning if unencodable Kanji remains offline so you can edit it to Kana before sending.

### 4. Abbreviations
- **Built-in Amateur Radio CW Dictionaries**: Pre-loaded with standard English Q-codes/abbreviations (~49 entries) and Japanese Wabun abbreviations/Q-codes (~34 entries).
- **Full CRUD & Persistence**: Search, filter (`All` / `English` / `Japanese`), add, edit, delete, reset to defaults, local JSON persistence on device (`localStorage` on web), and JSON import/export.

---

## Project Architecture

```text
lib/
├── main.dart                                # Root Material 3 application
├── constants/                               # All named constants (zero magic literals in logic)
│   ├── abbreviation_defaults.dart           # Default English & Wabun CW abbreviation tables
│   ├── app_constants.dart
│   ├── audio_constants.dart
│   ├── chart_constants.dart
│   ├── math_constants.dart
│   ├── morse_tables.dart                    # International + Wabun katakana & normalization maps
│   ├── signal_constants.dart
│   ├── transmit_constants.dart              # CW TX, visual lamp, mic RX, and tab constants
│   └── ui_strings.dart
├── models/                                  # Immutable domain models & DTOs
├── services/
│   ├── platform_io*.dart                    # Conditional web/native IO, Isolate, and persistence bridge
│   ├── audio/                               # WAV codec, native decoders, loaders, player, transmitter, mic RX
│   ├── dsp/                                 # FFT, Butterworth filtfilt, Hilbert envelope, spectrogram
│   ├── morse/                               # Pulse extractor, decoder, encoder, abbreviation service & repo
│   └── analysis_pipeline.dart               # End-to-end DSP orchestrator
└── ui/
    ├── theme/app_theme.dart
    ├── screens/home_screen.dart             # Responsive 4-tab NavigationRail / NavigationBar workbench
    └── widgets/                             # Charts, result card, Transmit, Conversation, Abbreviations tabs
```

---

## Coding Standards

1. **English-Only Source & Documentation**: All identifiers, comments, UI text, error messages, tests, and docs use English. Japanese characters are strictly isolated to `lib/constants/morse_tables.dart` and `lib/constants/abbreviation_defaults.dart`.
2. **Zero Magic Numbers or Inline Literals (Except `0` and `""`)**: Verified statically via `test/coding_standards_test.dart` using `package:analyzer`.

---

## Platform Microphone & Media Permissions

- **Android**: `INTERNET` and `RECORD_AUDIO` in `android/app/src/main/AndroidManifest.xml`
- **iOS**: `NSMicrophoneUsageDescription` in `ios/Runner/Info.plist`
- **macOS**: `NSMicrophoneUsageDescription` in `macos/Runner/Info.plist`, plus `com.apple.security.network.client`, `com.apple.security.files.user-selected.read-write`, and `com.apple.security.device.audio-input` in entitlements.
- **Windows**: Media Foundation audio decoder channel in `windows/runner/audio_decoder_channel.cpp`.
- **Web**: Uses browser Web Audio API (`decodeAudioData`) for compressed audio formats, `localStorage` for abbreviation persistence, and browser microphone permissions via `record_web` (requires HTTPS or `localhost`). Remote audio URLs must allow CORS.

---

## Running, Building & Testing

```bash
flutter pub get
dart analyze --fatal-infos
flutter test --reporter expanded
```

Build standalone native and web packages:

```bash
flutter build apk --release        # Android APK
flutter build ios --release        # iOS
flutter build macos --release      # macOS .app
flutter build windows --release    # Windows .exe
flutter build linux --release      # Linux executable
flutter build web --release        # Web app (JavaScript, build/web)
flutter build web --wasm           # Web app (WebAssembly, build/web)
```

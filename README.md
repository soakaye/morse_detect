# Morse Signal Detector (`morse_detect`)

**Language**: English | [Japanese](README_ja.md)

> [!IMPORTANT]
> **Disclaimer**: This is just a casual hobby / for-fun project, **not** a serious or high-precision Morse code tool. Detection accuracy can be unreliable (especially on noisy audio or music). Do not rely on it for critical, emergency, or professional use. It is provided as-is, and **there are no plans for future updates or maintenance**.

A standalone, cross-platform native application built with **Flutter (Dart)** for detecting, expanding, encoding, transmitting, and conversing in **International Morse** and **Japanese Wabun Morse**, with a bilingual **English / Japanese** UI.

Supported target platforms: **Android**, **iOS**, **macOS**, **Windows**, **Linux**, and **Web**.

---

## Screenshots

| Analyze (Detected Blocks & Decoding) | Analyze (Waveform, Spectrogram & Envelope) |
| :---: | :---: |
| ![Analyze tab](docs/screenshots/en/01_analyze.png) | ![Signal charts](docs/screenshots/en/02_analyze_charts.png) |

| Transmit (Auto-Abbreviate & CW Preview) | Conversation (QSO & File RX) |
| :---: | :---: |
| ![Transmit tab](docs/screenshots/en/03_transmit.png) | ![Conversation tab](docs/screenshots/en/04_conversation.png) |

| Abbreviations (English & Wabun Dictionary) |
| :---: |
| ![Abbreviations tab](docs/screenshots/en/05_abbreviations.png) |

---

## Features (4-Tab Workbench)

### 1. Analyze
- **Audio Input (Native Codecs Only — No FFmpeg)**: Local audio files, remote HTTPS audio URLs (plain HTTP permitted only for `localhost`, `127.0.0.1`, and `::1`; CORS required on web), YouTube media URLs (native builds; prefers MP4 containers on Apple/Windows), and debug-only demo samples. Unsupported extensions are rejected before reading file bytes. Decode-time temporary files are deleted immediately in `finally`, generated playback clips stay in memory (`BytesSource`) across native and web builds, and temporary sessions are cleaned up both on app exit (`AppLifecycleListener.onExitRequested` / `onDetach` / `dispose`) and on startup as a crash safeguard.
  - **macOS / iOS / Windows**: `WAV`, `MP3`, `M4A`, `AAC`, `FLAC`
  - **Linux**: `WAV` (pure-Dart PCM 8/16/24/32-bit & 32-bit IEEE float decoder)
  - **Android / Web**: `WAV`, `MP3`, `M4A`, `AAC`, `OGG`, `FLAC`, `WebM`, `Opus`
- **Debug-Only Demo Samples**: In debug builds (`kDebugMode`), choose from 4 built-in synthesized presets (`wabunAndIntlQso`, `internationalOnly`, `wabunOnly`, `sosWithInterference`) plus any real audio files placed under `assets/demo/`.
- **Collapsible Clip Range**: Optional start/end clip range selector stays collapsed until needed.
- **DSP Engine (Background Isolate)**: `package:fftea` FFT carrier detection, auto-region crop with configurable surrounding context margin, zero-phase 4th-order Butterworth bandpass filtering (`filtfilt`), FFT Hilbert envelope, STFT Magma spectrogram, and adaptive WPM / manual threshold pulse extraction.
- **Expanded Sentences & Annotations**: Automatically expands CW Q-codes and English/Japanese abbreviations into readable sentences alongside inline expansion chips (for example, `TNX -> thank you`), with a `Both / EN / JA` result filter and cleaner empty-state handling.
- **Synchronized Visualizations**: Raw surrounding waveform, spectrogram, and bandpass envelope rendered in static `RepaintBoundary` layers separated from a lightweight live overlay (`ChartOverlayPainter`). Supports hover crosshair, live playhead, **tap-to-seek** across charts, playback of original surrounding and isolated Morse clips, WAV export, and JSON report export.
- **Advanced Parameters**: Grouped into three sections with a **Pending changes** indicator and a promoted `FilledButton` **Re-analyze** action.

### 2. Transmit
- **Bidirectional Text-to-CW Encoding**: Enter English text or Japanese Hiragana/Katakana/mixed Kanji. Includes a **Convert to Kana** button and automatic conversion on TX (Hiragana-to-Katakana conversion, small-kana normalization, and dakuten/handakuten decomposition note).
- **Encoding Cache & Auto-Abbreviate**: Caches encoded Morse sequences and synthesized audio to avoid redundant regeneration during UI animations. Optional longest-phrase-first compression into standard CW abbreviations before encoding.
- **CW Tone, Signal Lamp & Scrolling Morse Progress Bar**: Configurable carrier frequency (`300-2000 Hz`) and speed (`5-40 WPM`) with quick preset chips (`Slow (12)`, `Standard (18)`, `Fast (25)`), raised-cosine ramped sine-wave playback, and 16-bit mono WAV export. Progress is shown as a fixed-unit (`10 px` dot width, 3x dash), horizontally auto-scrolling Morse pulse timeline synchronized directly to the audio playback clock.

### 3. Conversation (QSO)
- **English / Japanese Switch**: Toggle Morse mode for incoming decoding/expansion and outgoing encoding/transmission, plus an AppBar **EN / JA** button for full UI localization.
- **Hybrid Microphone RX, File RX & Debug Sample RX**: Start/stop live PCM16 microphone capture with a real-time RMS level meter and optional automatic silence-timeout commit (`1.8 s` default after detected tone onset), import an audio file directly into the chat timeline, or inject a **Sample RX** preset in debug builds.
- **Interactive Chat Timeline**: Auto-scrolls smoothly to new messages and displays Morse patterns, decoded/raw CW text, expanded natural sentences, expansion chips, audio replay, a matching scrolling Morse pulse indicator, and an **Inspect Waveform** button that opens the received signal inside the Analyze tab.
- **Streamlined Toolbar & Dialogs**: Secondary controls live in an **Options** dialog (including an online REST translation privacy notice), and clearing history asks for confirmation first.
- **Bidirectional Multilingual Translation (Free, Offline-First on Mobile)**: Select your language (`Translation: Off` or 15 major languages) while keeping the Morse side in English (International) or Japanese (Wabun).
  - **Android & iOS**: Uses on-device Google ML Kit Translation strictly for language models you explicitly download in **Offline Models** (~30 MB each; no automatic downloads).
  - **Desktop, Web & Non-Downloaded Mobile Languages**: Routes to free, API-key-free REST endpoints (Google Translate free endpoint primary with `dt=rm` romanization, MyMemory official free API fallback).
  - **Clear Translate-Then-Send Flow**: When translation preview is required before sending, the primary action switches to **Translate**; once translated (or when **Auto-send translated TX** is enabled), it sends the CW transmission. Mixed Kanji input is automatically converted to Katakana in Wabun mode even when translation is off, with IME composition guarded on submit and inline warnings for any unencodable Kanji remaining offline.

### 4. Abbreviations
- **Built-in Amateur Radio CW Dictionaries**: Pre-loaded with standard English Q-codes/abbreviations (~49 entries) and Japanese Wabun abbreviations/Q-codes (~34 entries).
- **Full CRUD, Confirmation & Persistence**: Search (with dedicated empty-search state), filter (`All` / `English` / `Japanese`), add, edit, delete with confirmation dialog and SnackBar **Undo**, reset to defaults, local JSON persistence on device (`localStorage` on web), and JSON import/export.

---

## Project Architecture

```text
assets/
└── demo/                                    # Optional bundled real audio demo files (debug builds)
lib/
├── main.dart                                # Root Material 3 app (material_ui, EN/JA delegates)
├── constants/                               # Named constants (non-obvious literals isolated here)
│   ├── abbreviation_defaults.dart           # Default English & Wabun CW abbreviation tables
│   ├── app_constants.dart
│   ├── audio_constants.dart                 # Per-platform native extensions & URL/WAV constants
│   ├── chart_constants.dart
│   ├── math_constants.dart
│   ├── morse_tables.dart                    # International + Wabun katakana & normalization maps
│   ├── signal_constants.dart
│   ├── translation_constants.dart
│   ├── transmit_constants.dart              # CW TX, fixed-unit Morse timeline, mic RX, tabs
│   ├── ui_strings.dart                      # English UI copy
│   └── ui_strings_ja.dart                   # Japanese UI copy
├── models/                                  # Immutable domain models & DTOs
├── services/
│   ├── platform_io*.dart                    # Conditional web/native IO, path, Isolate, temp cleanup
│   ├── audio/                               # WAV codec, native decoders, loaders, player, transmitter, mic RX
│   ├── dsp/                                 # fftea FFT, Butterworth filtfilt, Hilbert envelope, spectrogram
│   ├── morse/                               # Pulse extractor, decoder, encoder, abbreviation service & repo
│   ├── translation/                         # ML Kit bridge, REST client, Kanji/Romaji-to-Katakana
│   └── analysis_pipeline.dart               # End-to-end DSP orchestrator
└── ui/
    ├── controllers/
    │   ├── analyze_controller.dart          # Analysis workflow, source loading, export & audio state
    │   └── conversation_controller.dart     # QSO timeline, mic/file/demo RX, translation & TX state
    ├── theme/
    │   ├── app_l10n.dart                    # EN/JA localization resolver
    │   └── app_theme.dart                   # Tonal Material 3 surface theme
    ├── screens/home_screen.dart             # Responsive 4-tab NavigationRail / NavigationBar workbench
    └── widgets/                             # Charts, result card, Transmit, Conversation, Abbreviations tabs
```

Key dependencies include `material_ui` (Material 3 UI & `GlobalMaterialLocalizations.delegates`), `fftea` (FFT computation), `path` (cross-platform path joining/parsing), `http`, `file_picker`, `audioplayers`, `record`, `youtube_explode_dart`, and `google_mlkit_translation`.

---

## Coding Standards

Project coding, modularity, security, and verification rules for contributors and AI coding agents are defined in [AGENTS.md](AGENTS.md) (and `.agents/rules/modularity.md`). Key requirements are enforced statically via `test/coding_standards_test.dart` (`package:analyzer`), including English-only source/`README.md`, named constants, and modular file/function size limits.

---

## Platform Permissions & Security

- **Android**: `INTERNET` and `RECORD_AUDIO` in `android/app/src/main/AndroidManifest.xml`, with `android:allowBackup="false"` and `android:usesCleartextTraffic="false"`. Streaming WAV output via `RandomAccessFile` with safe `MediaCodec` cleanup.
- **iOS**: `NSMicrophoneUsageDescription` in `ios/Runner/Info.plist`, safe `CFGetTypeID` checks, and streaming `FileHandle` WAV output in `ios/Runner/AppDelegate.swift`.
- **macOS**: App Sandbox **enabled** (`com.apple.security.app-sandbox = true`) in both `DebugProfile.entitlements` and `Release.entitlements`, alongside `com.apple.security.network.client`, `com.apple.security.files.user-selected.read-write`, `com.apple.security.device.audio-input`, and `NSMicrophoneUsageDescription`. Streaming WAV decode uses native Core Audio without FFmpeg.
- **Windows**: Media Foundation audio decoder channel in `windows/runner/audio_decoder_channel.cpp` with `unique_ptr` ownership managed by `FlutterWindow`, background worker thread decoding (`CoInitializeEx`/`CoUninitialize`), and streaming WAV output.
- **Web**: Flutter-compatible `Content-Security-Policy` meta tag in `web/index.html`, browser Web Audio API (`decodeAudioData`) for compressed audio formats, `localStorage` for abbreviation persistence, and browser microphone permissions via `record_web` (requires HTTPS or `localhost`). Remote audio URLs must use HTTPS (except localhost) and allow CORS.
- **Remote Audio Safeguards**: Native and web loaders validate extensions against platform-native codec support before reading bytes, enforce HTTPS for non-localhost URLs, cap download sizes, and clean up temporary session directories automatically.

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
flutter build macos --debug        # macOS debug .app (includes Demo Samples & Sample RX)
flutter build macos --release      # macOS release .app
flutter build windows --release    # Windows .exe
flutter build linux --release      # Linux executable
flutter build web --release        # Web app (JavaScript, build/web)
flutter build web --wasm           # Web app (WebAssembly, build/web)
```

## Deploying Web App to Google Cloud Run

The repository includes a zero-dependency Node.js static server (`deploy/cloud_run/server.mjs`), a `Procfile`, and a `.gcloudignore` allowlist so the compiled `build/web/` bundle can be deployed directly to Cloud Run with `--no-build` (compatible with both Google Cloud Starter Tier and standard GCP projects).

1. **Build the CSP-compatible release bundle** (bundles CanvasKit locally under `build/web/canvaskit/` so the strict Content-Security-Policy in `web/index.html` stays intact without external CDN scripts):

```bash
flutter build web --release --csp --no-web-resources-cdn --web-content-hash
```

2. **Preview uploaded files and optionally smoke-test locally**:

```bash
gcloud meta list-files-for-upload
PORT=8080 node deploy/cloud_run/server.mjs
```

   Verify `GET /healthz` returns `200`, `index.html` and `flutter_bootstrap.js` return `Cache-Control: no-cache`, and `canvaskit/*.wasm` returns `Content-Type: application/wasm` without `immutable` caching.

3. **Deploy to Cloud Run**:

```bash
# Starter Tier (add --max=1 --no-cpu-boost)
CLOUDSDK_CORE_INTERACTIVE_UX_STYLE=OFF gcloud alpha run deploy morse-detect \
  --project="${PROJECT_ID}" \
  --source . --no-build --base-image=nodejs22 --run-upload \
  --region="${REGION}" --allow-unauthenticated \
  --max=1 --no-cpu-boost \
  --labels=managed-by=antigravity --quiet

# Standard GCP project (BYOP): omit --max=1 --no-cpu-boost
```

   Cloud Run terminates HTTPS automatically, enabling browser microphone capture (`record_web`) in the Conversation tab. Note that the web build does not support YouTube URL downloads, and remote HTTPS audio URLs must allow CORS.


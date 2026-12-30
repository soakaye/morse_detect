# Repository Guidelines (`AGENTS.md`)

This file is the canonical coding and architecture guideline for AI coding agents and contributors working in `morse_detect`.

## 1. Core Coding Standards (Statically Enforced)

Enforced by `test/coding_standards_test.dart` using `package:analyzer`:

1. **English-Only Source & Primary Docs**
   - All identifiers, comments, error messages, tests, and `README.md` MUST be written in English.
   - Japanese characters (Hiragana, Katakana, Kanji) are strictly isolated to:
     - `lib/constants/morse_tables.dart`
     - `lib/constants/abbreviation_defaults.dart`
     - `lib/constants/ui_strings_ja.dart`
     - `README_ja.md` (localized README; excluded from the `README.md` check)
2. **Zero Non-Obvious Magic Literals (outside `lib/constants/`)**
   - Define named constants under `lib/constants/` for domain values, colors, dimensions, thresholds, durations, and user-facing strings.
   - Permitted inline values:
     - Small obvious integers: `-1, 0, 1, 2, 3, 4, 8, 10, 16, 100`
     - Obvious doubles: `-1.0, 0.0, 0.5, 1.0, 2.0, 3.0, 100.0`
     - Short non-alphanumeric punctuation/separator strings (`length <= 2`)
3. **Modular File & Function Sizes (outside `lib/constants/`)**
   - **File length**: Target **<= 400 lines**; hard limit **500 lines**.
   - **Function / method / `build()` length**: Target **<= 60 lines**; hard limit **80 lines**.
   - Pre-existing oversized files/functions are tracked in `_legacyFileLineBaselines` and `_legacyFunctionLineBaselines` inside `test/coding_standards_test.dart`. Never raise those numbers; lower or remove entries when refactoring.
   - See `.agents/rules/modularity.md` for decomposition conventions across `lib/ui/` and `lib/services/`.

## 2. Lint & Type-Safety Rules

Configured in `analysis_options.yaml`:

- Strict mode enabled: `strict-casts`, `strict-inference`, `strict-raw-types`.
- Key linter rules: `avoid_print`, `prefer_const_constructors`, `prefer_const_declarations`, `prefer_final_fields`, `prefer_final_locals`, `prefer_single_quotes`, `always_declare_return_types`, `unawaited_futures`.
- Keep `material_ui` (do **not** replace with `package:flutter/material.dart`). Use `GlobalMaterialLocalizations.delegates` from `material_ui` for localization.
- Prefer standard libraries already in `pubspec.yaml` (`fftea` for FFT, `path` for filesystem paths, `RegExp.escape()` for regex escaping) over custom re-implementations.

## 3. Architecture & Decomposition

- **Single primary responsibility per file** under `lib/`.
- **UI (`lib/ui/`)**:
  - Screens (`lib/ui/screens/`) handle layout, navigation, and wiring to controllers (`lib/ui/controllers/`).
  - Extract cohesive sub-widgets, dialogs, toolbars, composers, and painters into focused files (`lib/ui/widgets/<feature>/` or `lib/ui/widgets/<feature>_<part>.dart`).
  - Use `context.tr(UiStrings.xxx)` for localized UI text and add matching entries to `lib/constants/ui_strings_ja.dart`.
- **Services & DSP (`lib/services/`)**:
  - Separate pipeline stages (scanning, scoring, carrier detection, decimation, filtering, serialization) into focused helper modules with pure functions where possible.
  - Platform-specific IO MUST go through `lib/services/platform_io*.dart` conditional imports so native, web, and test builds remain decoupled.
- **Debug-only features**:
  - Gate demo sample selectors and `Sample RX` strictly behind `kDebugMode`.

## 4. Audio, Security & Temp-File Policies

- **No FFmpeg / External Binaries**: Support only pure-Dart WAV decoding and OS-native audio codecs:
  - macOS / iOS / Windows: `wav`, `mp3`, `m4a`, `aac`, `flac`
  - Linux: `wav`
  - Android / Web: `wav`, `mp3`, `m4a`, `aac`, `ogg`, `flac`, `webm`, `opus`
- **Validate Before Reading**: Reject unsupported extensions against `PlatformIo.supportedAudioExtensions` before reading file bytes.
- **Network Safety**: Enforce HTTPS for remote URLs (plain HTTP allowed only for `localhost`, `127.0.0.1`, `::1`). Respect download size limits (`AudioConstants.maxDownloadBytes`).
- **Platform Hardening**:
  - Keep macOS App Sandbox enabled (`com.apple.security.app-sandbox = true`) in both `DebugProfile.entitlements` and `Release.entitlements`.
  - Keep Android `android:allowBackup="false"` and `android:usesCleartextTraffic="false"`.
  - Maintain the Flutter-compatible `Content-Security-Policy` meta tag in `web/index.html`.
- **Temp-File Lifecycle**:
  - Always clean up decode-time temp directories inside `finally` via `PlatformIo.deleteTempFileParent(...)`.
  - Keep post-analysis playback clips in memory (`BytesSource`) across native and web builds — do not re-introduce disk persistence for analysis clips.
  - Keep `PlatformIo.cleanupTempSessions()` on startup (crash safeguard) and on exit (`AppLifecycleListener.onExitRequested`, `onDetach`, `dispose`). Do **not** delete temp sessions on background pause (`paused` / `hidden` / `inactive`).

## 5. Required Verification

After any code change under `lib/` or `test/`, run:

```bash
dart analyze --fatal-infos
flutter test --reporter expanded
```

For quick rule-only checks during refactors:

```bash
flutter test test/coding_standards_test.dart --reporter expanded
```

Do not claim a platform build or runtime check passed unless you actually executed it.

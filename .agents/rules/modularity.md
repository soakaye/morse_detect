---
description: Keep Dart files, widgets, classes, and functions compact by splitting cohesive responsibilities into separate modules.
trigger: always_on
---

# Modularity & Decomposition Rules

See [AGENTS.md](../../AGENTS.md) for the full repository coding, security, and verification guidelines. To keep widgets, screens, and services readable, maintainable, and easy to review, every change under `lib/` (excluding `lib/constants/` data/constant tables) MUST follow these size and decomposition guidelines.

## Size Targets & Hard Limits

- **File length**: Target **<= 400 lines**; hard limit **500 lines**.
  - Existing files currently above 500 lines are tracked in the temporary baseline map inside `test/coding_standards_test.dart` and MUST NOT grow beyond their recorded limit; lower or remove the entry whenever a file is split.
- **Function / method / `build()` length**: Target **<= 60 lines**; hard limit **80 lines** (new or refactored code).
  - Extract cohesive subtrees into dedicated `StatelessWidget` / `StatefulWidget` classes instead of long helper methods or deeply nested `build()` trees.
- **Single primary responsibility per file**: Aim for one primary public class/widget per file. Keep tightly coupled tiny private helper classes (< ~100 lines) alongside it only when doing so keeps the file within the target length.

## Where to Split

- **UI widgets & screens (`lib/ui/`)**:
  - Put reusable or substantial sub-widgets, dialogs, painters, and toolbar/composer sections into focused files (for example, `lib/ui/widgets/<feature>_<part>.dart` or a cohesive subdirectory like `lib/ui/widgets/<feature>/`).
  - Keep screens (`lib/ui/screens/`) focused on layout, tab wiring, and delegating state/business logic to controllers (`lib/ui/controllers/`).
- **Services & DSP (`lib/services/`)**:
  - Separate distinct pipeline stages (for example, scanning/tracking, harmonic rejection, envelope extraction, decimation, or serialization) into focused helper modules with clear inputs/outputs and pure static/instance functions.
- **No magic literals or non-English prose**:
  - Newly created files still follow the existing English-only and named-constant rules verified by `test/coding_standards_test.dart`.

## Verification

- Run `dart analyze --fatal-infos` and `flutter test test/coding_standards_test.dart` after creating or modifying files under `lib/`.

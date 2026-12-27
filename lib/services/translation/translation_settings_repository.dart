import 'dart:convert';

import '../../constants/app_constants.dart';
import '../../constants/translation_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/translation_models.dart';
import '../platform_io.dart';

/// Persists Conversation (QSO) translation preferences locally.
class TranslationSettingsRepository {
  /// Creates a [TranslationSettingsRepository].
  TranslationSettingsRepository({
    Future<String?> Function(String fileName)? reader,
    Future<void> Function(String fileName, String content)? writer,
  })  : _reader = reader ?? PlatformIo.readAppDataText,
        _writer = writer ?? PlatformIo.writeAppDataText,
        _settings = const TranslationSettings();

  final Future<String?> Function(String fileName) _reader;
  final Future<void> Function(String fileName, String content) _writer;
  TranslationSettings _settings;

  /// Current in-memory translation settings.
  TranslationSettings get settings => _settings;

  /// Loads persisted translation settings from storage if available.
  Future<void> load() async {
    final String? raw = await _reader(TranslationConstants.settingsFileName);
    if (raw == null || raw.trim().isEmpty) {
      return;
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, Object?>) {
        _settings = TranslationSettings.fromJson(decoded);
      }
    } on FormatException {
      _settings = const TranslationSettings();
    }
  }

  /// Updates and persists [next] settings.
  Future<void> save(TranslationSettings next) async {
    _settings = next;
    final JsonEncoder encoder = JsonEncoder.withIndent(
      UiStrings.space * AppConstants.jsonIndentSpaces,
    );
    await _writer(
      TranslationConstants.settingsFileName,
      encoder.convert(next.toJson()),
    );
  }
}

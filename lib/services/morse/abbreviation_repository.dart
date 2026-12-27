import 'dart:convert';

import '../../constants/abbreviation_defaults.dart';
import '../../constants/app_constants.dart';
import '../../constants/audio_constants.dart';
import '../../constants/transmit_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/abbreviation_entry.dart';
import '../../models/morse_language.dart';
import '../platform_io.dart';

/// Manages editable CW abbreviation definitions with local JSON persistence.
class AbbreviationRepository {
  /// Creates an [AbbreviationRepository] pre-populated with built-in defaults.
  AbbreviationRepository({
    Future<String?> Function(String fileName)? reader,
    Future<void> Function(String fileName, String content)? writer,
  })  : _reader = reader ?? PlatformIo.readAppDataText,
        _writer = writer ?? PlatformIo.writeAppDataText,
        _entries = buildDefaults();

  final Future<String?> Function(String fileName) _reader;
  final Future<void> Function(String fileName, String content) _writer;
  List<AbbreviationEntry> _entries;

  /// Read-only view of all active abbreviation definitions.
  List<AbbreviationEntry> get entries =>
      List<AbbreviationEntry>.unmodifiable(_entries);

  /// Constructs a fresh list of built-in English and Japanese CW abbreviations.
  static List<AbbreviationEntry> buildDefaults() {
    final List<AbbreviationEntry> defaults = <AbbreviationEntry>[];
    for (final (String id, String code, String expansion, List<String> aliases)
        in AbbreviationDefaults.englishEntries) {
      defaults.add(
        AbbreviationEntry(
          id: id,
          language: MorseLanguage.english,
          code: code,
          expansion: expansion,
          aliases: aliases,
          isDefault: true,
        ),
      );
    }
    for (final (String id, String code, String expansion, List<String> aliases)
        in AbbreviationDefaults.japaneseEntries) {
      defaults.add(
        AbbreviationEntry(
          id: id,
          language: MorseLanguage.japanese,
          code: code,
          expansion: expansion,
          aliases: aliases,
          isDefault: true,
        ),
      );
    }
    return defaults;
  }

  /// Loads persisted abbreviation definitions from storage if present.
  Future<void> load() async {
    final String? raw =
        await _reader(AudioConstants.abbreviationsCustomFileName);
    if (raw == null || raw.trim().isEmpty) {
      return;
    }
    try {
      final List<AbbreviationEntry> parsed = _decodeJsonList(raw);
      if (parsed.isNotEmpty) {
        _entries = parsed;
      }
    } on FormatException {
      // Preserve defaults if saved JSON is corrupted.
      _entries = buildDefaults();
    }
  }

  /// Adds a new custom abbreviation entry and persists the updated table.
  Future<AbbreviationEntry> addEntry({
    required MorseLanguage language,
    required String code,
    required String expansion,
    List<String> aliases = const <String>[],
  }) async {
    final String trimmedCode = code.trim();
    final String trimmedExpansion = expansion.trim();
    if (trimmedCode.isEmpty || trimmedExpansion.isEmpty) {
      throw const FormatException(UiStrings.errorAbbrevRequiredFields);
    }

    final String id =
        '${TransmitConstants.customIdPrefix}${DateTime.now().microsecondsSinceEpoch}';
    final AbbreviationEntry entry = AbbreviationEntry(
      id: id,
      language: language,
      code: trimmedCode,
      expansion: trimmedExpansion,
      aliases: aliases,
      isDefault: false,
    );
    _entries = <AbbreviationEntry>[entry, ..._entries];
    await _persist();
    return entry;
  }

  /// Updates an existing abbreviation entry by ID and persists the change.
  Future<void> updateEntry(AbbreviationEntry updated) async {
    final String trimmedCode = updated.code.trim();
    final String trimmedExpansion = updated.expansion.trim();
    if (trimmedCode.isEmpty || trimmedExpansion.isEmpty) {
      throw const FormatException(UiStrings.errorAbbrevRequiredFields);
    }
    final AbbreviationEntry sanitized = updated.copyWith(
      code: trimmedCode,
      expansion: trimmedExpansion,
    );
    _entries = _entries
        .map(
          (AbbreviationEntry existing) =>
              existing.id == sanitized.id ? sanitized : existing,
        )
        .toList();
    await _persist();
  }

  /// Deletes an abbreviation entry by [id] and persists the change.
  Future<void> deleteEntry(String id) async {
    _entries = _entries
        .where((AbbreviationEntry entry) => entry.id != id)
        .toList();
    await _persist();
  }

  /// Restores all built-in default abbreviations and persists them.
  Future<void> resetToDefaults() async {
    _entries = buildDefaults();
    await _persist();
  }

  /// Serializes the active abbreviation table to formatted JSON.
  String exportJson() {
    final JsonEncoder encoder = JsonEncoder.withIndent(
      UiStrings.space * AppConstants.jsonIndentSpaces,
    );
    return encoder.convert(<String, Object>{
      UiStrings.jsonKeyAbbrevVersion: UiStrings.abbrevSchemaVersion,
      UiStrings.jsonKeyAbbrevItems: _entries
          .map((AbbreviationEntry entry) => entry.toJson())
          .toList(growable: false),
    });
  }

  /// Imports abbreviation definitions from [rawJson], replaces the table, and
  /// returns the number of entries imported.
  Future<int> importJson(String rawJson) async {
    final List<AbbreviationEntry> parsed = _decodeJsonList(rawJson);
    if (parsed.isEmpty) {
      throw const FormatException(UiStrings.errorAbbrevInvalidJson);
    }
    _entries = parsed;
    await _persist();
    return parsed.length;
  }

  Future<void> _persist() async {
    await _writer(AudioConstants.abbreviationsCustomFileName, exportJson());
  }

  List<AbbreviationEntry> _decodeJsonList(String rawJson) {
    final Object? decoded;
    try {
      decoded = jsonDecode(rawJson);
    } on FormatException {
      throw const FormatException(UiStrings.errorAbbrevInvalidJson);
    }

    final List<Object?>? items;
    if (decoded is Map<String, Object?>) {
      final Object? candidate = decoded[UiStrings.jsonKeyAbbrevItems];
      items = candidate is List<Object?> ? candidate : null;
    } else if (decoded is List<Object?>) {
      items = decoded;
    } else {
      items = null;
    }

    if (items == null) {
      throw const FormatException(UiStrings.errorAbbrevInvalidJson);
    }

    final List<AbbreviationEntry> result = <AbbreviationEntry>[];
    for (final Object? item in items) {
      if (item is! Map<String, Object?>) {
        throw const FormatException(UiStrings.errorAbbrevInvalidJson);
      }
      result.add(AbbreviationEntry.fromJson(item));
    }
    return result;
  }
}

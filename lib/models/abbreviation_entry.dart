import '../constants/ui_strings.dart';
import 'morse_language.dart';

/// Immutable CW abbreviation definition entry supporting bidirectional mapping.
class AbbreviationEntry {
  /// Creates an [AbbreviationEntry].
  const AbbreviationEntry({
    required this.id,
    required this.language,
    required this.code,
    required this.expansion,
    this.aliases = const <String>[],
    this.isDefault = false,
  });

  /// Unique identifier used for updates and deletions.
  final String id;

  /// Language table to which this abbreviation belongs.
  final MorseLanguage language;

  /// Short Morse/CW token (for example, `TNX`, `QTH`, or a Wabun short word).
  final String code;

  /// Full natural-language expansion displayed in decoded results.
  final String expansion;

  /// Additional phrase aliases matched during reverse text-to-CW compression.
  final List<String> aliases;

  /// Whether this entry originates from the built-in default table.
  final bool isDefault;

  /// Returns a copy with selectively updated fields.
  AbbreviationEntry copyWith({
    String? id,
    MorseLanguage? language,
    String? code,
    String? expansion,
    List<String>? aliases,
    bool? isDefault,
  }) {
    return AbbreviationEntry(
      id: id ?? this.id,
      language: language ?? this.language,
      code: code ?? this.code,
      expansion: expansion ?? this.expansion,
      aliases: aliases ?? this.aliases,
      isDefault: isDefault ?? this.isDefault,
    );
  }

  /// Serializes this entry into a JSON-compatible map.
  Map<String, Object> toJson() {
    return <String, Object>{
      UiStrings.jsonKeyAbbrevId: id,
      UiStrings.jsonKeyAbbrevLanguage: language.storageKey,
      UiStrings.jsonKeyAbbrevCode: code,
      UiStrings.jsonKeyAbbrevExpansion: expansion,
      UiStrings.jsonKeyAbbrevAliases: aliases,
      UiStrings.jsonKeyAbbrevIsDefault: isDefault,
    };
  }

  /// Parses an [AbbreviationEntry] from a JSON map.
  factory AbbreviationEntry.fromJson(Map<String, Object?> json) {
    final Object? rawId = json[UiStrings.jsonKeyAbbrevId];
    final Object? rawLang = json[UiStrings.jsonKeyAbbrevLanguage];
    final Object? rawCode = json[UiStrings.jsonKeyAbbrevCode];
    final Object? rawExpansion = json[UiStrings.jsonKeyAbbrevExpansion];
    final Object? rawAliases = json[UiStrings.jsonKeyAbbrevAliases];
    final Object? rawDefault = json[UiStrings.jsonKeyAbbrevIsDefault];

    if (rawCode is! String ||
        rawCode.trim().isEmpty ||
        rawExpansion is! String ||
        rawExpansion.trim().isEmpty) {
      throw const FormatException(UiStrings.errorAbbrevInvalidJson);
    }

    final List<String> parsedAliases = <String>[];
    if (rawAliases is List<Object?>) {
      for (final Object? item in rawAliases) {
        if (item is String && item.trim().isNotEmpty) {
          parsedAliases.add(item.trim());
        }
      }
    }

    final MorseLanguage language = rawLang is String
        ? MorseLanguageX.fromStorageKey(rawLang)
        : MorseLanguage.english;

    final String id =
        (rawId is String && rawId.trim().isNotEmpty) ? rawId.trim() : rawCode;

    return AbbreviationEntry(
      id: id,
      language: language,
      code: rawCode.trim(),
      expansion: rawExpansion.trim(),
      aliases: parsedAliases,
      isDefault: rawDefault is bool ? rawDefault : false,
    );
  }
}

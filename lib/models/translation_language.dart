import '../constants/translation_constants.dart';
import '../constants/ui_strings.dart';
import 'morse_language.dart';

/// User-selectable language for bidirectional Conversation (QSO) translation.
enum TranslationLanguage {
  /// Translation disabled.
  off,

  /// English.
  english,

  /// Japanese.
  japanese,

  /// Chinese (Simplified).
  chineseSimplified,

  /// Korean.
  korean,

  /// Spanish.
  spanish,

  /// French.
  french,

  /// German.
  german,

  /// Italian.
  italian,

  /// Portuguese.
  portuguese,

  /// Russian.
  russian,

  /// Arabic.
  arabic,

  /// Hindi.
  hindi,

  /// Thai.
  thai,

  /// Vietnamese.
  vietnamese,

  /// Indonesian.
  indonesian,
}

/// Helper extensions on [TranslationLanguage].
extension TranslationLanguageX on TranslationLanguage {
  /// All 15 active languages supported by both ML Kit and REST providers.
  static const List<TranslationLanguage> supportedLanguages =
      <TranslationLanguage>[
    TranslationLanguage.english,
    TranslationLanguage.japanese,
    TranslationLanguage.chineseSimplified,
    TranslationLanguage.korean,
    TranslationLanguage.spanish,
    TranslationLanguage.french,
    TranslationLanguage.german,
    TranslationLanguage.italian,
    TranslationLanguage.portuguese,
    TranslationLanguage.russian,
    TranslationLanguage.arabic,
    TranslationLanguage.hindi,
    TranslationLanguage.thai,
    TranslationLanguage.vietnamese,
    TranslationLanguage.indonesian,
  ];

  /// Whether translation is active.
  bool get isEnabled => this != TranslationLanguage.off;

  /// Storage key and REST API language code.
  String get apiCode {
    switch (this) {
      case TranslationLanguage.off:
        return TranslationConstants.codeOff;
      case TranslationLanguage.english:
        return TranslationConstants.codeEn;
      case TranslationLanguage.japanese:
        return TranslationConstants.codeJa;
      case TranslationLanguage.chineseSimplified:
        return TranslationConstants.codeZhCn;
      case TranslationLanguage.korean:
        return TranslationConstants.codeKo;
      case TranslationLanguage.spanish:
        return TranslationConstants.codeEs;
      case TranslationLanguage.french:
        return TranslationConstants.codeFr;
      case TranslationLanguage.german:
        return TranslationConstants.codeDe;
      case TranslationLanguage.italian:
        return TranslationConstants.codeIt;
      case TranslationLanguage.portuguese:
        return TranslationConstants.codePt;
      case TranslationLanguage.russian:
        return TranslationConstants.codeRu;
      case TranslationLanguage.arabic:
        return TranslationConstants.codeAr;
      case TranslationLanguage.hindi:
        return TranslationConstants.codeHi;
      case TranslationLanguage.thai:
        return TranslationConstants.codeTh;
      case TranslationLanguage.vietnamese:
        return TranslationConstants.codeVi;
      case TranslationLanguage.indonesian:
        return TranslationConstants.codeId;
    }
  }

  /// Storage key persisted in settings JSON.
  String get storageKey => apiCode;

  /// BCP-47 code expected by Google ML Kit Translation.
  String get mlKitBcpCode {
    if (this == TranslationLanguage.chineseSimplified) {
      return TranslationConstants.codeZhMlKit;
    }
    return apiCode;
  }

  /// Human-readable English label displayed in UI widgets.
  String get displayLabel {
    switch (this) {
      case TranslationLanguage.off:
        return UiStrings.translationOffLabel;
      case TranslationLanguage.english:
        return UiStrings.langNameEnglish;
      case TranslationLanguage.japanese:
        return UiStrings.langNameJapanese;
      case TranslationLanguage.chineseSimplified:
        return UiStrings.langNameChineseSimplified;
      case TranslationLanguage.korean:
        return UiStrings.langNameKorean;
      case TranslationLanguage.spanish:
        return UiStrings.langNameSpanish;
      case TranslationLanguage.french:
        return UiStrings.langNameFrench;
      case TranslationLanguage.german:
        return UiStrings.langNameGerman;
      case TranslationLanguage.italian:
        return UiStrings.langNameItalian;
      case TranslationLanguage.portuguese:
        return UiStrings.langNamePortuguese;
      case TranslationLanguage.russian:
        return UiStrings.langNameRussian;
      case TranslationLanguage.arabic:
        return UiStrings.langNameArabic;
      case TranslationLanguage.hindi:
        return UiStrings.langNameHindi;
      case TranslationLanguage.thai:
        return UiStrings.langNameThai;
      case TranslationLanguage.vietnamese:
        return UiStrings.langNameVietnamese;
      case TranslationLanguage.indonesian:
        return UiStrings.langNameIndonesian;
    }
  }

  /// Parses a serialized storage key back into a [TranslationLanguage].
  static TranslationLanguage fromStorageKey(String? raw) {
    if (raw == null || raw.isEmpty) {
      return TranslationLanguage.off;
    }
    for (final TranslationLanguage lang in TranslationLanguage.values) {
      if (lang.storageKey == raw) {
        return lang;
      }
    }
    return TranslationLanguage.off;
  }

  /// Maps a Morse language mode to its corresponding [TranslationLanguage].
  static TranslationLanguage fromMorseLanguage(MorseLanguage lang) {
    return lang == MorseLanguage.japanese
        ? TranslationLanguage.japanese
        : TranslationLanguage.english;
  }
}

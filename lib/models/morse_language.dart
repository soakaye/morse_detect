import '../constants/transmit_constants.dart';
import '../constants/ui_strings.dart';

/// Supported Morse code language modes for decoding, expansion, and encoding.
enum MorseLanguage {
  /// International Morse code and English CW abbreviations.
  english,

  /// Japanese Wabun Morse code and Japanese CW abbreviations.
  japanese,
}

/// Helper extensions on [MorseLanguage].
extension MorseLanguageX on MorseLanguage {
  /// Compact serialization key stored in JSON files.
  String get storageKey => this == MorseLanguage.english
      ? TransmitConstants.languageKeyEnglish
      : TransmitConstants.languageKeyJapanese;

  /// Human-readable English label displayed in UI widgets.
  String get displayLabel => this == MorseLanguage.english
      ? UiStrings.languageEnglish
      : UiStrings.languageJapanese;

  /// Parses a serialized language key back into a [MorseLanguage].
  static MorseLanguage fromStorageKey(String raw) {
    return raw == TransmitConstants.languageKeyJapanese
        ? MorseLanguage.japanese
        : MorseLanguage.english;
  }
}

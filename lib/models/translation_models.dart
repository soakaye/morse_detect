import '../constants/translation_constants.dart';
import '../constants/ui_strings.dart';
import 'translation_language.dart';

/// Identifies which translation backend produced a translated message.
enum TranslationEngine {
  /// No translation was applied (passthrough).
  none,

  /// On-device offline Google ML Kit translation (Android/iOS).
  mlKitOffline,

  /// Google Translate free endpoint.
  googleFree,

  /// MyMemory official free translation API.
  myMemoryFree,
}

/// Helper extensions on [TranslationEngine].
extension TranslationEngineX on TranslationEngine {
  /// Human-readable English badge label for UI display.
  String get displayLabel {
    switch (this) {
      case TranslationEngine.none:
        return '';
      case TranslationEngine.mlKitOffline:
        return UiStrings.engineBadgeMlKit;
      case TranslationEngine.googleFree:
        return UiStrings.engineBadgeGoogle;
      case TranslationEngine.myMemoryFree:
        return UiStrings.engineBadgeMyMemory;
    }
  }
}

/// Result returned by a single translation operation.
class TranslationResult {
  /// Creates a [TranslationResult].
  const TranslationResult({
    required this.translatedText,
    required this.sourceLanguage,
    required this.targetLanguage,
    required this.engine,
    this.transliteration,
    this.morseReadyText,
    this.unencodableWabunChars = const <String>[],
  });

  /// Natural translated text.
  final String translatedText;

  /// Source language of the input text.
  final TranslationLanguage sourceLanguage;

  /// Target language of the translated text.
  final TranslationLanguage targetLanguage;

  /// Engine that performed the translation.
  final TranslationEngine engine;

  /// Optional romaji transliteration provided by the backend.
  final String? transliteration;

  /// Normalized text ready for CW encoding (ASCII English or Katakana Wabun).
  final String? morseReadyText;

  /// Characters in [morseReadyText] that cannot be encoded in Wabun Morse.
  final List<String> unencodableWabunChars;

  /// True when Wabun TX still contains unencodable Kanji or symbols.
  bool get hasUnencodableWabunChars => unencodableWabunChars.isNotEmpty;
}

/// Persisted user preferences for Conversation (QSO) translation.
class TranslationSettings {
  /// Creates [TranslationSettings].
  const TranslationSettings({
    this.userLanguage = TranslationLanguage.off,
    this.autoSendTranslatedTx = false,
  });

  /// Selected user language (`off` disables translation).
  final TranslationLanguage userLanguage;

  /// When true, Send TX translates and transmits immediately without pausing
  /// for preview confirmation (unless unencodable Wabun Kanji remains).
  final bool autoSendTranslatedTx;

  /// Returns a copy with updated fields.
  TranslationSettings copyWith({
    TranslationLanguage? userLanguage,
    bool? autoSendTranslatedTx,
  }) {
    return TranslationSettings(
      userLanguage: userLanguage ?? this.userLanguage,
      autoSendTranslatedTx: autoSendTranslatedTx ?? this.autoSendTranslatedTx,
    );
  }

  /// Serializes this settings object to a JSON map.
  Map<String, Object> toJson() {
    return <String, Object>{
      TranslationConstants.jsonKeyUserLanguage: userLanguage.storageKey,
      TranslationConstants.jsonKeyAutoSendTranslatedTx: autoSendTranslatedTx,
    };
  }

  /// Parses [TranslationSettings] from a JSON map.
  factory TranslationSettings.fromJson(Map<String, Object?> json) {
    final Object? rawLang = json[TranslationConstants.jsonKeyUserLanguage];
    final Object? rawAutoSend =
        json[TranslationConstants.jsonKeyAutoSendTranslatedTx];
    return TranslationSettings(
      userLanguage: TranslationLanguageX.fromStorageKey(
        rawLang is String ? rawLang : null,
      ),
      autoSendTranslatedTx: rawAutoSend is bool ? rawAutoSend : false,
    );
  }
}

/// Download status for a single on-device ML Kit language model.
class OfflineModelStatus {
  /// Creates an [OfflineModelStatus].
  const OfflineModelStatus({
    required this.language,
    required this.isDownloaded,
    this.isDownloading = false,
  });

  /// Language corresponding to this model.
  final TranslationLanguage language;

  /// True if the model is stored on the device.
  final bool isDownloaded;

  /// True if a download is currently in progress.
  final bool isDownloading;

  /// Returns a copy with updated flags.
  OfflineModelStatus copyWith({
    bool? isDownloaded,
    bool? isDownloading,
  }) {
    return OfflineModelStatus(
      language: language,
      isDownloaded: isDownloaded ?? this.isDownloaded,
      isDownloading: isDownloading ?? this.isDownloading,
    );
  }
}

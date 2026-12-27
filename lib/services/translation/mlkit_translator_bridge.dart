import '../../models/translation_language.dart';
import 'mlkit_translator_stub.dart'
    if (dart.library.io) 'mlkit_translator_native.dart' as impl;

/// Platform-neutral abstraction over on-device offline ML Kit translation.
abstract class OfflineTranslatorBackend {
  /// Returns true on Android and iOS where Google ML Kit Translation runs.
  bool get isSupported;

  /// Returns true if the offline model for [language] is already downloaded.
  Future<bool> isModelDownloaded(TranslationLanguage language);

  /// Explicitly downloads the offline model for [language].
  Future<bool> downloadModel(TranslationLanguage language);

  /// Deletes the downloaded offline model for [language].
  Future<bool> deleteModel(TranslationLanguage language);

  /// Translates [text] offline from [source] to [target].
  Future<String> translate({
    required String text,
    required TranslationLanguage source,
    required TranslationLanguage target,
  });

  /// Releases any native translator resources.
  Future<void> dispose();
}

/// Creates the appropriate [OfflineTranslatorBackend] for the active platform.
OfflineTranslatorBackend createPlatformOfflineTranslator() =>
    impl.createOfflineTranslatorImpl();

import '../../constants/ui_strings.dart';
import '../../models/translation_language.dart';
import 'mlkit_translator_bridge.dart';

/// Stub backend used on web and unsupported runtimes.
class _UnsupportedOfflineTranslator implements OfflineTranslatorBackend {
  const _UnsupportedOfflineTranslator();

  @override
  bool get isSupported => false;

  @override
  Future<bool> isModelDownloaded(TranslationLanguage language) async => false;

  @override
  Future<bool> downloadModel(TranslationLanguage language) async => false;

  @override
  Future<bool> deleteModel(TranslationLanguage language) async => false;

  @override
  Future<String> translate({
    required String text,
    required TranslationLanguage source,
    required TranslationLanguage target,
  }) async {
    throw UnsupportedError(UiStrings.errorMlKitUnsupportedPlatform);
  }

  @override
  Future<void> dispose() async {}
}

/// Returns the unsupported stub backend for web/non-IO targets.
OfflineTranslatorBackend createOfflineTranslatorImpl() =>
    const _UnsupportedOfflineTranslator();

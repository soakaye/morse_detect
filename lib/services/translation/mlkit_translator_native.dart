import 'dart:io';

import 'package:google_mlkit_translation/google_mlkit_translation.dart';

import '../../constants/ui_strings.dart';
import '../../models/translation_language.dart';
import 'mlkit_translator_bridge.dart';

/// Native Android/iOS implementation backed by Google ML Kit Translation.
class _MlKitOfflineTranslator implements OfflineTranslatorBackend {
  _MlKitOfflineTranslator()
      : _isMobile = Platform.isAndroid || Platform.isIOS;

  final bool _isMobile;
  OnDeviceTranslatorModelManager? _modelManager;

  OnDeviceTranslatorModelManager get _manager =>
      _modelManager ??= OnDeviceTranslatorModelManager();

  @override
  bool get isSupported => _isMobile;

  @override
  Future<bool> isModelDownloaded(TranslationLanguage language) async {
    if (!_isMobile) {
      return false;
    }
    final TranslateLanguage? mlLang = _toMlKitLanguage(language);
    if (mlLang == null) {
      return false;
    }
    return _manager.isModelDownloaded(mlLang.bcpCode);
  }

  @override
  Future<bool> downloadModel(TranslationLanguage language) async {
    if (!_isMobile) {
      return false;
    }
    final TranslateLanguage? mlLang = _toMlKitLanguage(language);
    if (mlLang == null) {
      return false;
    }
    return _manager.downloadModel(mlLang.bcpCode, isWifiRequired: false);
  }

  @override
  Future<bool> deleteModel(TranslationLanguage language) async {
    if (!_isMobile) {
      return false;
    }
    final TranslateLanguage? mlLang = _toMlKitLanguage(language);
    if (mlLang == null) {
      return false;
    }
    return _manager.deleteModel(mlLang.bcpCode);
  }

  @override
  Future<String> translate({
    required String text,
    required TranslationLanguage source,
    required TranslationLanguage target,
  }) async {
    if (!_isMobile) {
      throw UnsupportedError(UiStrings.errorMlKitUnsupportedPlatform);
    }
    final TranslateLanguage? mlSource = _toMlKitLanguage(source);
    final TranslateLanguage? mlTarget = _toMlKitLanguage(target);
    if (mlSource == null || mlTarget == null) {
      throw UnsupportedError(UiStrings.errorMlKitUnsupportedPlatform);
    }
    final OnDeviceTranslator translator = OnDeviceTranslator(
      sourceLanguage: mlSource,
      targetLanguage: mlTarget,
    );
    try {
      return await translator.translateText(text);
    } finally {
      await translator.close();
    }
  }

  @override
  Future<void> dispose() async {
    _modelManager = null;
  }

  TranslateLanguage? _toMlKitLanguage(TranslationLanguage language) {
    switch (language) {
      case TranslationLanguage.off:
        return null;
      case TranslationLanguage.english:
        return TranslateLanguage.english;
      case TranslationLanguage.japanese:
        return TranslateLanguage.japanese;
      case TranslationLanguage.chineseSimplified:
        return TranslateLanguage.chinese;
      case TranslationLanguage.korean:
        return TranslateLanguage.korean;
      case TranslationLanguage.spanish:
        return TranslateLanguage.spanish;
      case TranslationLanguage.french:
        return TranslateLanguage.french;
      case TranslationLanguage.german:
        return TranslateLanguage.german;
      case TranslationLanguage.italian:
        return TranslateLanguage.italian;
      case TranslationLanguage.portuguese:
        return TranslateLanguage.portuguese;
      case TranslationLanguage.russian:
        return TranslateLanguage.russian;
      case TranslationLanguage.arabic:
        return TranslateLanguage.arabic;
      case TranslationLanguage.hindi:
        return TranslateLanguage.hindi;
      case TranslationLanguage.thai:
        return TranslateLanguage.thai;
      case TranslationLanguage.vietnamese:
        return TranslateLanguage.vietnamese;
      case TranslationLanguage.indonesian:
        return TranslateLanguage.indonesian;
    }
  }
}

/// Returns the ML Kit offline backend on Android/iOS (and inactive on desktop).
OfflineTranslatorBackend createOfflineTranslatorImpl() =>
    _MlKitOfflineTranslator();

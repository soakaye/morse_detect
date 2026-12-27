import '../../models/morse_language.dart';
import '../../models/translation_language.dart';
import '../../models/translation_models.dart';
import 'mlkit_translator_bridge.dart';
import 'rest_translation_client.dart';
import 'romaji_to_katakana.dart';

/// Unified Conversation translation facade routing between on-device offline
/// ML Kit (Android/iOS, explicitly downloaded models only) and free REST APIs
/// (Google Translate free endpoint primary, MyMemory fallback).
class ConversationTranslationService {
  /// Creates a [ConversationTranslationService].
  ConversationTranslationService({
    OfflineTranslatorBackend? offlineBackend,
    RestTranslationClient? restClient,
  })  : _offlineBackend = offlineBackend ?? createPlatformOfflineTranslator(),
        _restClient = restClient ?? RestTranslationClient(),
        _ownsOfflineBackend = offlineBackend == null,
        _ownsRestClient = restClient == null;

  final OfflineTranslatorBackend _offlineBackend;
  final RestTranslationClient _restClient;
  final bool _ownsOfflineBackend;
  final bool _ownsRestClient;

  /// True when the active platform supports offline ML Kit models.
  bool get supportsOfflineModels => _offlineBackend.isSupported;

  /// Returns whether the offline model for [language] is downloaded.
  Future<bool> isModelDownloaded(TranslationLanguage language) =>
      _offlineBackend.isModelDownloaded(language);

  /// Explicitly downloads the offline model for [language].
  Future<bool> downloadModel(TranslationLanguage language) =>
      _offlineBackend.downloadModel(language);

  /// Deletes the offline model for [language].
  Future<bool> deleteModel(TranslationLanguage language) =>
      _offlineBackend.deleteModel(language);

  /// Loads download status for all 15 supported languages.
  Future<List<OfflineModelStatus>> loadAllModelStatuses() async {
    final List<OfflineModelStatus> statuses = <OfflineModelStatus>[];
    for (final TranslationLanguage lang
        in TranslationLanguageX.supportedLanguages) {
      final bool downloaded = await _offlineBackend.isModelDownloaded(lang);
      statuses.add(
        OfflineModelStatus(
          language: lang,
          isDownloaded: downloaded,
        ),
      );
    }
    return statuses;
  }

  /// Translates a decoded RX Morse sentence into [userLanguage].
  Future<TranslationResult> translateForReceive({
    required String text,
    required MorseLanguage morseLanguage,
    required TranslationLanguage userLanguage,
  }) async {
    final TranslationLanguage source =
        TranslationLanguageX.fromMorseLanguage(morseLanguage);
    final String trimmed = text.trim();
    if (!userLanguage.isEnabled || source == userLanguage || trimmed.isEmpty) {
      return TranslationResult(
        translatedText: trimmed,
        sourceLanguage: source,
        targetLanguage: userLanguage,
        engine: TranslationEngine.none,
      );
    }

    final ({
      String translatedText,
      TranslationEngine engine,
      String? transliteration,
    }) raw = await _translateWithRouting(
      text: trimmed,
      source: source,
      target: userLanguage,
    );

    return TranslationResult(
      translatedText: raw.translatedText,
      sourceLanguage: source,
      targetLanguage: userLanguage,
      engine: raw.engine,
      transliteration: raw.transliteration,
    );
  }

  /// Converts mixed Kanji-Kana Japanese [text] into Katakana via romaji reading.
  Future<TranslationResult> convertJapaneseToKatakana(String text) async {
    final String trimmed = text.trim();
    if (trimmed.isEmpty) {
      return const TranslationResult(
        translatedText: '',
        sourceLanguage: TranslationLanguage.japanese,
        targetLanguage: TranslationLanguage.japanese,
        engine: TranslationEngine.none,
        morseReadyText: '',
      );
    }
    if (!RomajiToKatakana.containsKanji(trimmed)) {
      return TranslationResult(
        translatedText: trimmed,
        sourceLanguage: TranslationLanguage.japanese,
        targetLanguage: TranslationLanguage.japanese,
        engine: TranslationEngine.none,
        morseReadyText: trimmed,
        unencodableWabunChars:
            RomajiToKatakana.findUnencodableWabunChars(trimmed),
      );
    }
    final String? romaji = await _restClient.fetchJapaneseRomaji(trimmed);
    final String candidate = (romaji != null && romaji.trim().isNotEmpty)
        ? RomajiToKatakana.convert(romaji)
        : trimmed;
    return TranslationResult(
      translatedText: trimmed,
      sourceLanguage: TranslationLanguage.japanese,
      targetLanguage: TranslationLanguage.japanese,
      engine: (romaji != null && romaji.trim().isNotEmpty)
          ? TranslationEngine.googleFree
          : TranslationEngine.none,
      transliteration: romaji,
      morseReadyText: candidate,
      unencodableWabunChars:
          RomajiToKatakana.findUnencodableWabunChars(candidate),
    );
  }

  /// Translates a user-typed TX message from [userLanguage] into the CW
  /// [morseLanguage] and prepares it for Morse encoding.
  Future<TranslationResult> translateForTransmit({
    required String text,
    required TranslationLanguage userLanguage,
    required MorseLanguage morseLanguage,
  }) async {
    final TranslationLanguage target =
        TranslationLanguageX.fromMorseLanguage(morseLanguage);
    final String trimmed = text.trim();
    if (trimmed.isEmpty) {
      return TranslationResult(
        translatedText: '',
        sourceLanguage: userLanguage,
        targetLanguage: target,
        engine: TranslationEngine.none,
        morseReadyText: '',
      );
    }

    // Direct Japanese mixed Kanji-Kana input in Wabun mode (including when
    // translation is off or user typed Japanese while another UI language is set).
    final bool isDirectJapaneseKanji =
        morseLanguage == MorseLanguage.japanese &&
            RomajiToKatakana.containsKanji(trimmed) &&
            (!userLanguage.isEnabled ||
                userLanguage == target ||
                RomajiToKatakana.containsKana(trimmed));
    if (isDirectJapaneseKanji) {
      return convertJapaneseToKatakana(trimmed);
    }

    if (!userLanguage.isEnabled || userLanguage == target) {
      final String ready = morseLanguage == MorseLanguage.english
          ? RomajiToKatakana.stripLatinDiacritics(trimmed)
          : trimmed;
      return TranslationResult(
        translatedText: trimmed,
        sourceLanguage: userLanguage,
        targetLanguage: target,
        engine: TranslationEngine.none,
        morseReadyText: ready,
        unencodableWabunChars: morseLanguage == MorseLanguage.japanese
            ? RomajiToKatakana.findUnencodableWabunChars(ready)
            : const <String>[],
      );
    }

    final ({
      String translatedText,
      TranslationEngine engine,
      String? transliteration,
    }) raw = await _translateWithRouting(
      text: trimmed,
      source: userLanguage,
      target: target,
    );

    if (morseLanguage == MorseLanguage.english) {
      final String asciiReady =
          RomajiToKatakana.stripLatinDiacritics(raw.translatedText);
      return TranslationResult(
        translatedText: raw.translatedText,
        sourceLanguage: userLanguage,
        targetLanguage: target,
        engine: raw.engine,
        transliteration: raw.transliteration,
        morseReadyText: asciiReady,
      );
    }

    // Japanese Wabun post-processing: convert Kanji via romaji to Katakana.
    String wabunCandidate = raw.translatedText;
    String? effectiveRomaji = raw.transliteration;
    if (RomajiToKatakana.containsKanji(raw.translatedText)) {
      if (effectiveRomaji == null || effectiveRomaji.trim().isEmpty) {
        effectiveRomaji =
            await _restClient.fetchJapaneseRomaji(raw.translatedText);
      }
      if (effectiveRomaji != null && effectiveRomaji.trim().isNotEmpty) {
        wabunCandidate = RomajiToKatakana.convert(effectiveRomaji);
      }
    }

    return TranslationResult(
      translatedText: raw.translatedText,
      sourceLanguage: userLanguage,
      targetLanguage: target,
      engine: raw.engine,
      transliteration: effectiveRomaji,
      morseReadyText: wabunCandidate,
      unencodableWabunChars:
          RomajiToKatakana.findUnencodableWabunChars(wabunCandidate),
    );
  }

  /// Disposes owned backend and HTTP client resources.
  Future<void> dispose() async {
    if (_ownsOfflineBackend) {
      await _offlineBackend.dispose();
    }
    if (_ownsRestClient) {
      _restClient.dispose();
    }
  }

  Future<
      ({
        String translatedText,
        TranslationEngine engine,
        String? transliteration,
      })> _translateWithRouting({
    required String text,
    required TranslationLanguage source,
    required TranslationLanguage target,
  }) async {
    if (_offlineBackend.isSupported) {
      try {
        final bool sourceReady =
            await _offlineBackend.isModelDownloaded(source);
        final bool targetReady =
            await _offlineBackend.isModelDownloaded(target);
        if (sourceReady && targetReady) {
          final String offlineText = await _offlineBackend.translate(
            text: text,
            source: source,
            target: target,
          );
          if (offlineText.trim().isNotEmpty) {
            return (
              translatedText: offlineText.trim(),
              engine: TranslationEngine.mlKitOffline,
              transliteration: null,
            );
          }
        }
      } catch (_) {
        // Fall through to free REST APIs if offline translation fails.
      }
    }

    final RestTranslationResponse rest = await _restClient.translate(
      text: text,
      source: source,
      target: target,
    );
    return (
      translatedText: rest.translatedText,
      engine: rest.engine,
      transliteration: rest.transliteration,
    );
  }
}

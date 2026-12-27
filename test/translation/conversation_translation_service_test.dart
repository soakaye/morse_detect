import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:morse_detect/models/morse_language.dart';
import 'package:morse_detect/models/translation_language.dart';
import 'package:morse_detect/models/translation_models.dart';
import 'package:morse_detect/services/translation/conversation_translation_service.dart';
import 'package:morse_detect/services/translation/mlkit_translator_bridge.dart';
import 'package:morse_detect/services/translation/rest_translation_client.dart';

class _FakeOfflineBackend implements OfflineTranslatorBackend {
  _FakeOfflineBackend({
    required this.isSupported,
    Set<TranslationLanguage>? downloaded,
    this.translateResult = 'offline result',
    this.shouldThrow = false,
  }) : downloaded = downloaded ?? <TranslationLanguage>{};

  @override
  final bool isSupported;
  final Set<TranslationLanguage> downloaded;
  final String translateResult;
  final bool shouldThrow;

  int translateCalls = 0;
  int downloadCalls = 0;

  @override
  Future<bool> isModelDownloaded(TranslationLanguage language) async =>
      downloaded.contains(language);

  @override
  Future<bool> downloadModel(TranslationLanguage language) async {
    downloadCalls += 1;
    downloaded.add(language);
    return true;
  }

  @override
  Future<bool> deleteModel(TranslationLanguage language) async {
    return downloaded.remove(language);
  }

  @override
  Future<String> translate({
    required String text,
    required TranslationLanguage source,
    required TranslationLanguage target,
  }) async {
    translateCalls += 1;
    if (shouldThrow) {
      throw Exception('ML Kit failure');
    }
    return translateResult;
  }

  @override
  Future<void> dispose() async {}
}

RestTranslationClient _mockRest({
  required String translatedText,
  String? romaji,
  bool failAll = false,
}) {
  return RestTranslationClient(
    client: MockClient((http.Request request) async {
      if (failAll) {
        return http.Response('offline', 503);
      }
      return http.Response(
        jsonEncode(<Object>[
          <Object>[
            <Object?>[translatedText, request.url.queryParameters['q'] ?? ''],
            if (romaji != null) <Object?>[null, null, romaji, romaji],
          ],
        ]),
        200,
        headers: <String, String>{
          'content-type': 'application/json; charset=utf-8',
        },
      );
    }),
  );
}

void main() {
  group('ConversationTranslationService', () {
    test('uses ML Kit offline only when BOTH source and target are downloaded',
        () async {
      final _FakeOfflineBackend offline = _FakeOfflineBackend(
        isSupported: true,
        downloaded: <TranslationLanguage>{
          TranslationLanguage.english,
          TranslationLanguage.japanese,
        },
        translateResult: 'ありがとう',
      );
      final ConversationTranslationService service =
          ConversationTranslationService(
        offlineBackend: offline,
        restClient: _mockRest(translatedText: 'rest'),
      );

      final TranslationResult res = await service.translateForReceive(
        text: 'thank you',
        morseLanguage: MorseLanguage.english,
        userLanguage: TranslationLanguage.japanese,
      );

      expect(res.engine, TranslationEngine.mlKitOffline);
      expect(res.translatedText, 'ありがとう');
      expect(offline.translateCalls, 1);
      expect(offline.downloadCalls, 0);
    });

    test('falls back to REST when only one model is downloaded (never auto-DLs)',
        () async {
      final _FakeOfflineBackend offline = _FakeOfflineBackend(
        isSupported: true,
        downloaded: <TranslationLanguage>{TranslationLanguage.english},
      );
      final ConversationTranslationService service =
          ConversationTranslationService(
        offlineBackend: offline,
        restClient: _mockRest(translatedText: 'ありがとう'),
      );

      final TranslationResult res = await service.translateForReceive(
        text: 'thank you',
        morseLanguage: MorseLanguage.english,
        userLanguage: TranslationLanguage.japanese,
      );

      expect(res.engine, TranslationEngine.googleFree);
      expect(res.translatedText, 'ありがとう');
      expect(offline.translateCalls, 0);
      expect(offline.downloadCalls, 0);
    });

    test('falls back to REST if ML Kit throws', () async {
      final _FakeOfflineBackend offline = _FakeOfflineBackend(
        isSupported: true,
        downloaded: <TranslationLanguage>{
          TranslationLanguage.english,
          TranslationLanguage.japanese,
        },
        shouldThrow: true,
      );
      final ConversationTranslationService service =
          ConversationTranslationService(
        offlineBackend: offline,
        restClient: _mockRest(translatedText: 'こんにちは'),
      );

      final TranslationResult res = await service.translateForReceive(
        text: 'hello',
        morseLanguage: MorseLanguage.english,
        userLanguage: TranslationLanguage.japanese,
      );

      expect(res.engine, TranslationEngine.googleFree);
      expect(res.translatedText, 'こんにちは');
      expect(offline.translateCalls, 1);
    });

    test('fetches online romaji when ML Kit Wabun TX returns Kanji', () async {
      final _FakeOfflineBackend offline = _FakeOfflineBackend(
        isSupported: true,
        downloaded: <TranslationLanguage>{
          TranslationLanguage.english,
          TranslationLanguage.japanese,
        },
        translateResult: '東京',
      );
      final ConversationTranslationService service =
          ConversationTranslationService(
        offlineBackend: offline,
        restClient: _mockRest(translatedText: '東京', romaji: 'Tōkyō'),
      );

      final TranslationResult res = await service.translateForTransmit(
        text: 'Tokyo',
        userLanguage: TranslationLanguage.english,
        morseLanguage: MorseLanguage.japanese,
      );

      expect(res.engine, TranslationEngine.mlKitOffline);
      expect(res.morseReadyText, 'トーキョー');
      expect(res.hasUnencodableWabunChars, isFalse);
    });

    test('reports unencodable Wabun Kanji when offline romaji lookup fails',
        () async {
      final _FakeOfflineBackend offline = _FakeOfflineBackend(
        isSupported: true,
        downloaded: <TranslationLanguage>{
          TranslationLanguage.english,
          TranslationLanguage.japanese,
        },
        translateResult: '東京',
      );
      final ConversationTranslationService service =
          ConversationTranslationService(
        offlineBackend: offline,
        restClient: _mockRest(translatedText: '東京', failAll: true),
      );

      final TranslationResult res = await service.translateForTransmit(
        text: 'Tokyo',
        userLanguage: TranslationLanguage.english,
        morseLanguage: MorseLanguage.japanese,
      );

      expect(res.engine, TranslationEngine.mlKitOffline);
      expect(res.hasUnencodableWabunChars, isTrue);
      expect(res.unencodableWabunChars, <String>['東', '京']);
    });

    test('strips Latin diacritics for International Morse TX', () async {
      final ConversationTranslationService service =
          ConversationTranslationService(
        offlineBackend: _FakeOfflineBackend(isSupported: false),
        restClient: _mockRest(translatedText: 'café'),
      );

      final TranslationResult res = await service.translateForTransmit(
        text: 'カフェ',
        userLanguage: TranslationLanguage.japanese,
        morseLanguage: MorseLanguage.english,
      );

      expect(res.translatedText, 'café');
      expect(res.morseReadyText, 'cafe');
    });

    test('returns passthrough for TranslationLanguage.off and same language',
        () async {
      final ConversationTranslationService service =
          ConversationTranslationService(
        offlineBackend: _FakeOfflineBackend(isSupported: false),
        restClient: _mockRest(translatedText: 'unused'),
      );

      final TranslationResult offRes = await service.translateForReceive(
        text: 'CQ CQ',
        morseLanguage: MorseLanguage.english,
        userLanguage: TranslationLanguage.off,
      );
      expect(offRes.engine, TranslationEngine.none);
      expect(offRes.translatedText, 'CQ CQ');

      final TranslationResult sameRes = await service.translateForReceive(
        text: 'CQ CQ',
        morseLanguage: MorseLanguage.english,
        userLanguage: TranslationLanguage.english,
      );
      expect(sameRes.engine, TranslationEngine.none);
      expect(sameRes.translatedText, 'CQ CQ');
    });

    test(
        'converts mixed Kanji-Kana to Katakana in Wabun mode even when translation is off or English',
        () async {
      final ConversationTranslationService service =
          ConversationTranslationService(
        offlineBackend: _FakeOfflineBackend(isSupported: false),
        restClient: _mockRest(
          translatedText: '東京は晴れです',
          romaji: 'Tōkyō wa haredesu',
        ),
      );

      final TranslationResult offRes = await service.translateForTransmit(
        text: '東京は晴れです',
        userLanguage: TranslationLanguage.off,
        morseLanguage: MorseLanguage.japanese,
      );
      expect(offRes.engine, TranslationEngine.googleFree);
      expect(offRes.morseReadyText, 'トーキョー ワ ハレデス');
      expect(offRes.hasUnencodableWabunChars, isFalse);

      final TranslationResult mixedWithEnUi =
          await service.translateForTransmit(
        text: '東京は晴れです',
        userLanguage: TranslationLanguage.english,
        morseLanguage: MorseLanguage.japanese,
      );
      expect(mixedWithEnUi.engine, TranslationEngine.googleFree);
      expect(mixedWithEnUi.morseReadyText, 'トーキョー ワ ハレデス');
      expect(mixedWithEnUi.hasUnencodableWabunChars, isFalse);
    });
  });
}

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:morse_detect/models/translation_language.dart';
import 'package:morse_detect/models/translation_models.dart';
import 'package:morse_detect/services/translation/rest_translation_client.dart';

void main() {
  group('RestTranslationClient', () {
    test('uses Google GTX primary with dt=t and dt=rm and parses romaji',
        () async {
      Uri? capturedUri;
      final MockClient mock = MockClient((http.Request request) async {
        capturedUri = request.url;
        final List<Object?> payload = <Object?>[
          <Object>[
            <Object?>['おはよう', 'Good morning'],
            <Object?>['、ありがとう', ', thank you'],
            <Object?>[null, null, 'Ohayō, arigatō'],
          ],
          null,
          'en',
        ];
        return http.Response(
          jsonEncode(payload),
          200,
          headers: <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      });

      final RestTranslationClient client = RestTranslationClient(client: mock);
      final RestTranslationResponse result = await client.translate(
        text: 'Good morning, thank you',
        source: TranslationLanguage.english,
        target: TranslationLanguage.japanese,
      );

      expect(capturedUri, isNotNull);
      expect(capturedUri!.host, 'translate.googleapis.com');
      expect(
        capturedUri!.queryParametersAll['dt'],
        containsAll(<String>['t', 'rm']),
      );
      expect(result.engine, TranslationEngine.googleFree);
      expect(result.translatedText, 'おはよう、ありがとう');
      expect(result.transliteration, 'Ohayō, arigatō');
    });

    test('falls back to MyMemory when Google returns HTTP 429', () async {
      final List<String> hosts = <String>[];
      final MockClient mock = MockClient((http.Request request) async {
        hosts.add(request.url.host);
        if (request.url.host == 'translate.googleapis.com') {
          return http.Response('Too Many Requests', 429);
        }
        expect(request.url.queryParameters['langpair'], 'en|ja');
        return http.Response(
          jsonEncode(<String, Object>{
            'responseData': <String, Object>{'translatedText': 'こんにちは'},
            'responseStatus': 200,
          }),
          200,
          headers: <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      });

      final RestTranslationClient client = RestTranslationClient(client: mock);
      final RestTranslationResponse result = await client.translate(
        text: 'Hello',
        source: TranslationLanguage.english,
        target: TranslationLanguage.japanese,
      );

      expect(
        hosts,
        <String>['translate.googleapis.com', 'api.mymemory.translated.net'],
      );
      expect(result.engine, TranslationEngine.myMemoryFree);
      expect(result.translatedText, 'こんにちは');
      expect(result.transliteration, isNull);
    });

    test('falls back to MyMemory when Google throws network error', () async {
      final MockClient mock = MockClient((http.Request request) async {
        if (request.url.host == 'translate.googleapis.com') {
          throw http.ClientException('Network down');
        }
        return http.Response(
          jsonEncode(<String, Object>{
            'responseData': <String, Object>{'translatedText': 'Thank you'},
            'responseStatus': '200',
          }),
          200,
        );
      });

      final RestTranslationClient client = RestTranslationClient(client: mock);
      final RestTranslationResponse result = await client.translate(
        text: 'ありがとう',
        source: TranslationLanguage.japanese,
        target: TranslationLanguage.english,
      );

      expect(result.engine, TranslationEngine.myMemoryFree);
      expect(result.translatedText, 'Thank you');
    });

    test('throws FormatException when both Google and MyMemory fail', () async {
      final MockClient mock = MockClient((http.Request request) async {
        return http.Response('Server Error', 500);
      });

      final RestTranslationClient client = RestTranslationClient(client: mock);
      await expectLater(
        () => client.translate(
          text: 'Hello',
          source: TranslationLanguage.english,
          target: TranslationLanguage.japanese,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('fetchJapaneseRomaji returns source romaji and null on error',
        () async {
      bool shouldFail = false;
      final MockClient mock = MockClient((http.Request request) async {
        if (shouldFail) {
          return http.Response('Error', 503);
        }
        return http.Response(
          jsonEncode(<Object>[
            <Object>[
              <Object?>['東京', '東京'],
              <Object?>[null, null, null, 'Tōkyō'],
            ],
          ]),
          200,
          headers: <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      });

      final RestTranslationClient client = RestTranslationClient(client: mock);
      expect(await client.fetchJapaneseRomaji('東京'), 'Tōkyō');

      shouldFail = true;
      expect(await client.fetchJapaneseRomaji('東京'), isNull);
    });
  });
}

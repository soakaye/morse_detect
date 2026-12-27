import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../constants/audio_constants.dart';
import '../../constants/translation_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/translation_language.dart';
import '../../models/translation_models.dart';

/// Response returned by [RestTranslationClient].
class RestTranslationResponse {
  /// Creates a [RestTranslationResponse].
  const RestTranslationResponse({
    required this.translatedText,
    required this.engine,
    this.transliteration,
  });

  /// Translated output text.
  final String translatedText;

  /// REST engine that fulfilled the request.
  final TranslationEngine engine;

  /// Optional romaji transliteration (populated by Google GTX when available).
  final String? transliteration;
}

/// Free API-key-free REST translation client using the Google Translate free
/// endpoint as primary (with `dt=rm` romanization) and MyMemory as fallback.
class RestTranslationClient {
  /// Creates a [RestTranslationClient] with an optional injectable [client].
  RestTranslationClient({http.Client? client})
      : _client = client ?? http.Client(),
        _ownsClient = client == null;

  final http.Client _client;
  final bool _ownsClient;

  /// Translates [text] from [source] to [target], trying Google first and
  /// falling back to MyMemory on any error.
  Future<RestTranslationResponse> translate({
    required String text,
    required TranslationLanguage source,
    required TranslationLanguage target,
  }) async {
    try {
      return await _translateWithGoogle(
        text: text,
        source: source,
        target: target,
      );
    } catch (_) {
      try {
        return await _translateWithMyMemory(
          text: text,
          source: source,
          target: target,
        );
      } catch (_) {
        throw const FormatException(
          UiStrings.errorTranslationBothBackendsFailed,
        );
      }
    }
  }

  /// Fetches Hepburn/Google romaji reading for [japaneseText] via Google GTX.
  /// Returns `null` on any network or parsing error.
  Future<String?> fetchJapaneseRomaji(String japaneseText) async {
    final String trimmed = japaneseText.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    try {
      final Uri uri = _buildGoogleUri(
        text: trimmed,
        sourceCode: TranslationConstants.codeJa,
        targetCode: TranslationConstants.codeJa,
      );
      final http.Response response = await _client
          .get(uri)
          .timeout(
            const Duration(
              seconds: TranslationConstants.requestTimeoutSeconds,
            ),
          );
      if (response.statusCode != AudioConstants.httpStatusOk) {
        return null;
      }
      final Object? decoded = jsonDecode(utf8.decode(response.bodyBytes));
      final ({String translated, String? romaji}) parsed =
          _parseGoogleResponse(decoded, preferSourceRomaji: true);
      final String? romaji = parsed.romaji?.trim();
      return (romaji != null && romaji.isNotEmpty) ? romaji : null;
    } catch (_) {
      return null;
    }
  }

  /// Disposes the underlying HTTP client if owned by this instance.
  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }

  Uri _buildGoogleUri({
    required String text,
    required String sourceCode,
    required String targetCode,
  }) {
    return Uri.https(
      TranslationConstants.googleTranslateHost,
      TranslationConstants.googleTranslatePath,
      <String, Object>{
        TranslationConstants.queryKeyClient:
            TranslationConstants.queryValueClientGtx,
        TranslationConstants.queryKeySourceLang: sourceCode,
        TranslationConstants.queryKeyTargetLang: targetCode,
        TranslationConstants.queryKeyDataType: <String>[
          TranslationConstants.queryValueDtTranslation,
          TranslationConstants.queryValueDtRomaji,
        ],
        TranslationConstants.queryKeyQuery: text,
      },
    );
  }

  Future<RestTranslationResponse> _translateWithGoogle({
    required String text,
    required TranslationLanguage source,
    required TranslationLanguage target,
  }) async {
    final Uri uri = _buildGoogleUri(
      text: text,
      sourceCode: source.apiCode,
      targetCode: target.apiCode,
    );
    final http.Response response = await _client
        .get(uri)
        .timeout(
          const Duration(seconds: TranslationConstants.requestTimeoutSeconds),
        );
    if (response.statusCode != AudioConstants.httpStatusOk) {
      throw FormatException(
        '${UiStrings.errorTranslationHttpPrefix}${response.statusCode}',
      );
    }
    final Object? decoded = jsonDecode(utf8.decode(response.bodyBytes));
    final ({String translated, String? romaji}) parsed =
        _parseGoogleResponse(decoded, preferSourceRomaji: false);
    if (parsed.translated.trim().isEmpty) {
      throw const FormatException(UiStrings.errorTranslationEmptyResponse);
    }
    return RestTranslationResponse(
      translatedText: parsed.translated.trim(),
      engine: TranslationEngine.googleFree,
      transliteration: parsed.romaji?.trim(),
    );
  }

  ({String translated, String? romaji}) _parseGoogleResponse(
    Object? decoded, {
    required bool preferSourceRomaji,
  }) {
    if (decoded is! List<Object?> || decoded.isEmpty) {
      throw const FormatException(UiStrings.errorTranslationEmptyResponse);
    }
    final Object? segments = decoded[0];
    if (segments is! List<Object?>) {
      throw const FormatException(UiStrings.errorTranslationEmptyResponse);
    }

    final StringBuffer translatedBuffer = StringBuffer();
    final StringBuffer romajiBuffer = StringBuffer();

    for (final Object? segment in segments) {
      if (segment is! List<Object?> ||
          segment.length < TranslationConstants.googleResponseSegmentMinLen) {
        continue;
      }
      final Object? piece = segment[0];
      if (piece is String) {
        translatedBuffer.write(piece);
      }

      String? segRomaji;
      if (segment.length > TranslationConstants.googleResponseRomajiIndex) {
        final Object? targetRm =
            segment[TranslationConstants.googleResponseRomajiIndex];
        if (targetRm is String && targetRm.isNotEmpty) {
          segRomaji = targetRm;
        }
      }
      if ((segRomaji == null || preferSourceRomaji) &&
          segment.length >
              TranslationConstants.googleResponseSourceRomajiIndex) {
        final Object? sourceRm =
            segment[TranslationConstants.googleResponseSourceRomajiIndex];
        if (sourceRm is String && sourceRm.isNotEmpty) {
          segRomaji = sourceRm;
        }
      }
      if (segRomaji != null) {
        romajiBuffer.write(segRomaji);
      }
    }

    final String romaji = romajiBuffer.toString();
    return (
      translated: translatedBuffer.toString(),
      romaji: romaji.isNotEmpty ? romaji : null,
    );
  }

  Future<RestTranslationResponse> _translateWithMyMemory({
    required String text,
    required TranslationLanguage source,
    required TranslationLanguage target,
  }) async {
    final Uri uri = Uri.https(
      TranslationConstants.myMemoryHost,
      TranslationConstants.myMemoryPath,
      <String, String>{
        TranslationConstants.queryKeyQuery: text,
        TranslationConstants.queryKeyLangPair:
            '${source.apiCode}${TranslationConstants.langPairPipe}${target.apiCode}',
      },
    );
    final http.Response response = await _client
        .get(uri)
        .timeout(
          const Duration(seconds: TranslationConstants.requestTimeoutSeconds),
        );
    if (response.statusCode != AudioConstants.httpStatusOk) {
      throw FormatException(
        '${UiStrings.errorTranslationHttpPrefix}${response.statusCode}',
      );
    }
    final Object? decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, Object?>) {
      throw const FormatException(UiStrings.errorTranslationEmptyResponse);
    }
    final Object? rawStatus =
        decoded[TranslationConstants.jsonKeyResponseStatus];
    final bool statusOk =
        rawStatus == TranslationConstants.myMemoryStatusOkInt ||
            rawStatus == TranslationConstants.myMemoryStatusOkString;
    if (!statusOk) {
      throw const FormatException(UiStrings.errorTranslationEmptyResponse);
    }
    final Object? data = decoded[TranslationConstants.jsonKeyResponseData];
    if (data is! Map<String, Object?>) {
      throw const FormatException(UiStrings.errorTranslationEmptyResponse);
    }
    final Object? translated =
        data[TranslationConstants.jsonKeyTranslatedText];
    if (translated is! String || translated.trim().isEmpty) {
      throw const FormatException(UiStrings.errorTranslationEmptyResponse);
    }
    return RestTranslationResponse(
      translatedText: translated.trim(),
      engine: TranslationEngine.myMemoryFree,
    );
  }
}

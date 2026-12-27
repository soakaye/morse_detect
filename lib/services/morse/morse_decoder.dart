import '../../constants/math_constants.dart';
import '../../constants/morse_tables.dart';
import '../../models/morse_decode_result.dart';
import 'pulse_extractor.dart';

/// Decodes grouped dot/dash patterns into International and Japanese Wabun Morse.
abstract final class MorseDecoder {
  /// Decodes a [PulseClassificationResult] into a [MorseDecodeResult].
  static MorseDecodeResult decode(PulseClassificationResult classification) {
    final List<List<String>> wordGroups = classification.wordGroups;
    final List<String> flatGroups = <String>[];
    for (final List<String> word in wordGroups) {
      flatGroups.addAll(word);
    }

    final String joinedPattern = flatGroups.join('');
    final String formattedPattern = wordGroups
        .map((List<String> word) => word.join(MorseTables.groupDisplaySeparator))
        .join(MorseTables.wordDisplaySeparator);

    final String intlGrouped = wordGroups
        .map(
          (List<String> word) => word
              .map(
                (String code) =>
                    MorseTables.intlMorseMap[code] ?? MorseTables.unknownSymbol,
              )
              .join(''),
        )
        .join(MorseTables.charSeparator);

    final String intlJoined = joinedPattern.isEmpty
        ? ''
        : (MorseTables.intlMorseMap[joinedPattern] ?? MorseTables.unknownSymbol);

    final String wabunRawGrouped = wordGroups
        .map(
          (List<String> word) => word
              .map(
                (String code) =>
                    MorseTables.wabunMorseMap[code] ?? MorseTables.unknownSymbol,
              )
              .join(MorseTables.charSeparator),
        )
        .join(MorseTables.wordDisplaySeparator);

    final String wabunComposed = wordGroups
        .map(
          (List<String> word) => _composeWabunWord(
            word
                .map(
                  (String code) =>
                      MorseTables.wabunMorseMap[code] ??
                      MorseTables.unknownSymbol,
                )
                .toList(growable: false),
          ),
        )
        .join(MorseTables.charSeparator);

    final String wabunJoined = joinedPattern.isEmpty
        ? ''
        : (MorseTables.wabunMorseMap[joinedPattern] ??
            MorseTables.unknownSymbol);

    return MorseDecodeResult(
      wordGroups: wordGroups,
      flatGroups: flatGroups,
      joinedPattern: joinedPattern,
      formattedPattern: formattedPattern,
      internationalGrouped: intlGrouped,
      internationalJoined: intlJoined,
      wabunComposed: wabunComposed,
      wabunRawGrouped: wabunRawGrouped,
      wabunJoined: wabunJoined,
      estimatedWpm: classification.estimatedWpm,
      effectiveDashThresholdMs: classification.effectiveDashThresholdMs,
      effectiveCharGapMs: classification.effectiveCharGapMs,
      effectiveWordGapMs: classification.effectiveWordGapMs,
    );
  }

  /// Combines Japanese Wabun dakuten and handakuten modifier marks with the
  /// immediately preceding base katakana character when valid.
  static String _composeWabunWord(List<String> rawChars) {
    final List<String> composed = <String>[];
    for (final String token in rawChars) {
      if (token == MorseTables.dakutenMark && composed.isNotEmpty) {
        final String? voiced = MorseTables.dakutenCompositionMap[composed.last];
        if (voiced != null) {
          composed[composed.length - MathConstants.intOne] = voiced;
          continue;
        }
      } else if (token == MorseTables.handakutenMark && composed.isNotEmpty) {
        final String? semiVoiced =
            MorseTables.handakutenCompositionMap[composed.last];
        if (semiVoiced != null) {
          composed[composed.length - MathConstants.intOne] = semiVoiced;
          continue;
        }
      }
      composed.add(token);
    }
    return composed.join('');
  }
}

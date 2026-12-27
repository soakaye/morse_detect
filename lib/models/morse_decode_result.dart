/// Decoded International and Japanese Wabun Morse results.
class MorseDecodeResult {
  /// Creates a [MorseDecodeResult].
  const MorseDecodeResult({
    required this.wordGroups,
    required this.flatGroups,
    required this.joinedPattern,
    required this.formattedPattern,
    required this.internationalGrouped,
    required this.internationalJoined,
    required this.wabunComposed,
    required this.wabunRawGrouped,
    required this.wabunJoined,
    required this.estimatedWpm,
    required this.effectiveDashThresholdMs,
    required this.effectiveCharGapMs,
    required this.effectiveWordGapMs,
  });

  /// Words containing character dot/dash groups.
  final List<List<String>> wordGroups;

  /// Flattened list of character dot/dash groups across all words.
  final List<String> flatGroups;

  /// Concatenated dot/dash sequence without character separators.
  final String joinedPattern;

  /// Display-friendly dot/dash sequence with character and word separators.
  final String formattedPattern;

  /// International Morse decoded word-by-word and character-by-character.
  final String internationalGrouped;

  /// International Morse lookup treating all pulses as one joined symbol.
  final String internationalJoined;

  /// Japanese Wabun decoded output with dakuten/handakuten composed into kana.
  final String wabunComposed;

  /// Japanese Wabun decoded character-by-character without diacritic merging.
  final String wabunRawGrouped;

  /// Japanese Wabun lookup treating all pulses as one joined symbol.
  final String wabunJoined;

  /// Estimated Morse transmission speed in words per minute (PARIS standard).
  final double estimatedWpm;

  /// Effective dot/dash threshold used during classification in milliseconds.
  final double effectiveDashThresholdMs;

  /// Effective character-gap threshold used during classification in milliseconds.
  final double effectiveCharGapMs;

  /// Effective word-gap threshold used during classification in milliseconds.
  final double effectiveWordGapMs;

  /// Returns true when at least one Morse group was decoded.
  bool get hasDecodedContent => flatGroups.isNotEmpty;
}

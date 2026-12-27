/// Records a single abbreviation code-to-expansion match for UI annotation.
class AbbreviationMatch {
  /// Creates an [AbbreviationMatch].
  const AbbreviationMatch({
    required this.code,
    required this.expansion,
  });

  /// Matched short CW code.
  final String code;

  /// Full natural-language expansion or matched phrase.
  final String expansion;
}

/// Output of expanding abbreviations inside a decoded Morse message.
class TextExpansionResult {
  /// Creates a [TextExpansionResult].
  const TextExpansionResult({
    required this.originalText,
    required this.expandedSentence,
    required this.matches,
  });

  /// Original decoded text before abbreviation expansion.
  final String originalText;

  /// Reconstructed readable sentence with abbreviations expanded.
  final String expandedSentence;

  /// Deduplicated list of abbreviations that were expanded.
  final List<AbbreviationMatch> matches;

  /// Returns true when at least one abbreviation matched.
  bool get hasMatches => matches.isNotEmpty;
}

/// Output of compressing natural text into CW abbreviations before encoding.
class TextCompressionResult {
  /// Creates a [TextCompressionResult].
  const TextCompressionResult({
    required this.originalText,
    required this.compressedText,
    required this.appliedMatches,
  });

  /// Original text typed by the user.
  final String originalText;

  /// Compressed CW text ready for Morse encoding.
  final String compressedText;

  /// Deduplicated list of phrase-to-abbreviation replacements applied.
  final List<AbbreviationMatch> appliedMatches;

  /// Returns true when at least one phrase was shortened.
  bool get hasMatches => appliedMatches.isNotEmpty;
}

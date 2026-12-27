import '../../constants/math_constants.dart';
import '../../constants/morse_tables.dart';
import '../../models/abbreviation_entry.dart';
import '../../models/abbreviation_transform_result.dart';
import '../../models/morse_language.dart';

/// Bidirectional CW abbreviation expander and phrase-to-code compressor.
abstract final class AbbreviationService {
  static final RegExp _whitespaceRegex =
      RegExp(MorseTables.whitespaceSplitPattern);
  static final RegExp _edgePunctRegex =
      RegExp(MorseTables.tokenEdgePunctuationPattern);

  /// Expands CW abbreviations inside [text] according to [language] using [entries].
  static TextExpansionResult expand({
    required String text,
    required MorseLanguage language,
    required List<AbbreviationEntry> entries,
  }) {
    final String trimmed = text.trim();
    if (trimmed.isEmpty) {
      return const TextExpansionResult(
        originalText: '',
        expandedSentence: '',
        matches: <AbbreviationMatch>[],
      );
    }

    final List<AbbreviationEntry> langEntries = entries
        .where((AbbreviationEntry e) => e.language == language)
        .toList(growable: false);

    if (language == MorseLanguage.english) {
      return _expandEnglish(trimmed, langEntries);
    }
    return _expandJapanese(trimmed, langEntries);
  }

  /// Compresses natural-language phrases in [text] into short CW codes using
  /// longest-phrase-first matching.
  static TextCompressionResult compress({
    required String text,
    required MorseLanguage language,
    required List<AbbreviationEntry> entries,
  }) {
    final String trimmed = text.trim();
    if (trimmed.isEmpty) {
      return const TextCompressionResult(
        originalText: '',
        compressedText: '',
        appliedMatches: <AbbreviationMatch>[],
      );
    }

    final List<_PhraseRule> rules = _buildCompressionRules(language, entries);
    if (rules.isEmpty) {
      return TextCompressionResult(
        originalText: trimmed,
        compressedText: trimmed,
        appliedMatches: const <AbbreviationMatch>[],
      );
    }

    if (language == MorseLanguage.english) {
      return _compressEnglish(trimmed, rules);
    }
    return _compressJapanese(trimmed, rules);
  }

  /// Converts Hiragana code points to Katakana and normalizes small kana.
  static String normalizeJapaneseKana(String input) {
    final StringBuffer buffer = StringBuffer();
    for (int i = 0; i < input.length; i++) {
      final int codeUnit = input.codeUnitAt(i);
      String ch;
      if (codeUnit >= MorseTables.hiraganaStartCodeUnit &&
          codeUnit <= MorseTables.hiraganaEndCodeUnit) {
        ch = String.fromCharCode(
          codeUnit + MorseTables.hiraganaToKatakanaOffset,
        );
      } else {
        ch = input[i];
      }
      buffer.write(MorseTables.smallKanaNormalizationMap[ch] ?? ch);
    }
    return buffer.toString();
  }

  static TextExpansionResult _expandEnglish(
    String text,
    List<AbbreviationEntry> entries,
  ) {
    final Map<String, AbbreviationEntry> lookup = <String, AbbreviationEntry>{};
    for (final AbbreviationEntry entry in entries) {
      lookup[entry.code.toUpperCase()] = entry;
    }

    final List<String> tokens = text.split(_whitespaceRegex);
    final List<String> expandedTokens = <String>[];
    final List<AbbreviationMatch> matches = <AbbreviationMatch>[];
    final Set<String> seenCodes = <String>{};

    for (final String token in tokens) {
      if (token.isEmpty) {
        continue;
      }
      final RegExpMatch? edgeMatch = _edgePunctRegex.firstMatch(token);
      if (edgeMatch == null) {
        expandedTokens.add(token);
        continue;
      }

      final String prefix = edgeMatch.group(MathConstants.intOne) ?? '';
      final String core = edgeMatch.group(MathConstants.intTwo) ?? token;
      final String suffix = edgeMatch.group(MathConstants.intThree) ?? '';
      final String upperCore = core.toUpperCase();
      final AbbreviationEntry? entry = lookup[upperCore];

      if (entry != null) {
        expandedTokens.add('$prefix${entry.expansion}$suffix');
        if (seenCodes.add(entry.code.toUpperCase())) {
          matches.add(
            AbbreviationMatch(code: entry.code, expansion: entry.expansion),
          );
        }
      } else {
        expandedTokens.add(token);
      }
    }

    return TextExpansionResult(
      originalText: text,
      expandedSentence: expandedTokens.join(MorseTables.sentenceBoundaryChar),
      matches: matches,
    );
  }

  static TextExpansionResult _expandJapanese(
    String text,
    List<AbbreviationEntry> entries,
  ) {
    final List<AbbreviationEntry> sortedEntries =
        List<AbbreviationEntry>.from(entries)
          ..sort(
            (AbbreviationEntry a, AbbreviationEntry b) =>
                b.code.length.compareTo(a.code.length),
          );

    final Map<String, AbbreviationEntry> exactLookup =
        <String, AbbreviationEntry>{};
    for (final AbbreviationEntry entry in sortedEntries) {
      exactLookup[normalizeJapaneseKana(entry.code).toUpperCase()] = entry;
    }

    final List<String> tokens = text.split(_whitespaceRegex);
    final List<String> expandedTokens = <String>[];
    final List<AbbreviationMatch> matches = <AbbreviationMatch>[];
    final Set<String> seenCodes = <String>{};

    for (final String token in tokens) {
      if (token.isEmpty) {
        continue;
      }
      final String normToken = normalizeJapaneseKana(token).toUpperCase();
      final AbbreviationEntry? exact = exactLookup[normToken];
      if (exact != null) {
        expandedTokens.add(exact.expansion);
        if (seenCodes.add(exact.code)) {
          matches.add(
            AbbreviationMatch(code: exact.code, expansion: exact.expansion),
          );
        }
        continue;
      }

      // Greedy longest-prefix scan for continuous katakana strings.
      final StringBuffer rebuilt = StringBuffer();
      int cursor = 0;
      while (cursor < normToken.length) {
        AbbreviationEntry? matchedEntry;
        int matchedLength = 0;
        for (final AbbreviationEntry entry in sortedEntries) {
          final String normCode =
              normalizeJapaneseKana(entry.code).toUpperCase();
          if (normCode.length <= MathConstants.intOne) {
            continue;
          }
          if (normToken.startsWith(normCode, cursor)) {
            matchedEntry = entry;
            matchedLength = normCode.length;
            break;
          }
        }
        if (matchedEntry != null) {
          rebuilt.write(matchedEntry.expansion);
          if (seenCodes.add(matchedEntry.code)) {
            matches.add(
              AbbreviationMatch(
                code: matchedEntry.code,
                expansion: matchedEntry.expansion,
              ),
            );
          }
          cursor += matchedLength;
        } else {
          rebuilt.write(token[cursor]);
          cursor += MathConstants.intOne;
        }
      }
      expandedTokens.add(rebuilt.toString());
    }

    return TextExpansionResult(
      originalText: text,
      expandedSentence: expandedTokens.join(MorseTables.sentenceBoundaryChar),
      matches: matches,
    );
  }

  static List<_PhraseRule> _buildCompressionRules(
    MorseLanguage language,
    List<AbbreviationEntry> entries,
  ) {
    final List<_PhraseRule> rules = <_PhraseRule>[];
    for (final AbbreviationEntry entry in entries) {
      if (entry.language != language) {
        continue;
      }
      final Set<String> phrases = <String>{entry.expansion, ...entry.aliases};
      for (final String phrase in phrases) {
        final String clean = phrase.trim();
        if (clean.isEmpty) {
          continue;
        }
        final String normalizedPhrase = language == MorseLanguage.english
            ? clean.toLowerCase()
            : _normalizeJapaneseMatchKey(clean);
        rules.add(
          _PhraseRule(
            phrase: normalizedPhrase,
            originalPhrase: clean,
            code: entry.code,
          ),
        );
      }
    }
    rules.sort(
      (_PhraseRule a, _PhraseRule b) =>
          b.phrase.length.compareTo(a.phrase.length),
    );
    return rules;
  }

  static TextCompressionResult _compressEnglish(
    String text,
    List<_PhraseRule> rules,
  ) {
    String working = text;
    final List<AbbreviationMatch> applied = <AbbreviationMatch>[];
    final Set<String> seenPairs = <String>{};

    for (final _PhraseRule rule in rules) {
      final String escaped = RegExp.escape(rule.phrase);
      final RegExp pattern = RegExp(
        '${MorseTables.wordBoundaryPattern}$escaped${MorseTables.wordBoundaryPattern}',
        caseSensitive: false,
      );
      if (pattern.hasMatch(working)) {
        working = working.replaceAll(pattern, rule.code.toUpperCase());
        final String pairKey = '${rule.originalPhrase}${rule.code}';
        if (seenPairs.add(pairKey)) {
          applied.add(
            AbbreviationMatch(
              code: rule.code,
              expansion: rule.originalPhrase,
            ),
          );
        }
      }
    }

    return TextCompressionResult(
      originalText: text,
      compressedText: working,
      appliedMatches: applied,
    );
  }

  static TextCompressionResult _compressJapanese(
    String text,
    List<_PhraseRule> rules,
  ) {
    String working = text;
    final List<AbbreviationMatch> applied = <AbbreviationMatch>[];
    final Set<String> seenPairs = <String>{};

    for (final _PhraseRule rule in rules) {
      // Length-preserving normalization guarantees match indices align 1:1 with `working`.
      final String normalizedWorking = _normalizeJapaneseMatchKey(working);
      final int matchIdx = normalizedWorking.indexOf(rule.phrase);
      if (matchIdx >= 0) {
        final StringBuffer rebuilt = StringBuffer();
        int cursor = 0;
        while (cursor < normalizedWorking.length) {
          final int found = normalizedWorking.indexOf(rule.phrase, cursor);
          if (found < 0) {
            rebuilt.write(working.substring(cursor));
            break;
          }
          rebuilt.write(working.substring(cursor, found));
          rebuilt.write(rule.code);
          cursor = found + rule.phrase.length;
        }
        working = rebuilt.toString();
        final String pairKey = '${rule.originalPhrase}${rule.code}';
        if (seenPairs.add(pairKey)) {
          applied.add(
            AbbreviationMatch(
              code: rule.code,
              expansion: rule.originalPhrase,
            ),
          );
        }
      }
    }

    return TextCompressionResult(
      originalText: text,
      compressedText: working,
      appliedMatches: applied,
    );
  }

  /// Normalizes Hiragana to Katakana, small kana to full size, and ASCII a-z
  /// to A-Z without ever changing UTF-16 string length (unlike `toUpperCase()`
  /// on characters such as `ß`).
  static String _normalizeJapaneseMatchKey(String input) {
    final String kana = normalizeJapaneseKana(input);
    final StringBuffer out = StringBuffer();
    for (int i = 0; i < kana.length; i++) {
      final int unit = kana.codeUnitAt(i);
      if (unit >= MorseTables.asciiLowerA && unit <= MorseTables.asciiLowerZ) {
        out.writeCharCode(unit - MorseTables.asciiCaseOffset);
      } else {
        out.writeCharCode(unit);
      }
    }
    return out.toString();
  }
}

class _PhraseRule {
  const _PhraseRule({
    required this.phrase,
    required this.originalPhrase,
    required this.code,
  });

  final String phrase;
  final String originalPhrase;
  final String code;
}

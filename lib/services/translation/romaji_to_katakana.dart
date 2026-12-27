import '../../constants/math_constants.dart';
import '../../constants/morse_tables.dart';
import '../../constants/translation_constants.dart';
import '../../models/morse_language.dart';
import '../morse/morse_encoder.dart';

/// Pure-Dart utility for converting Hepburn/Kunrei romaji to Katakana,
/// detecting Kanji, validating Wabun encodability, and stripping Latin
/// diacritics for International Morse transmission.
abstract final class RomajiToKatakana {
  /// Converts [romaji] text into Katakana suitable for Wabun Morse encoding.
  static String convert(String romaji) {
    if (romaji.isEmpty) {
      return '';
    }
    final String expanded = _expandMacrons(romaji.toLowerCase());
    final StringBuffer out = StringBuffer();
    final int len = expanded.length;
    int i = 0;

    while (i < len) {
      final String ch = expanded[i];

      // Handle apostrophe separator after 'n' (e.g., kon'nichiwa -> katakana N).
      if (ch == MorseTables.romajiCharN &&
          i + MathConstants.intOne < len &&
          _isApostrophe(expanded[i + MathConstants.intOne])) {
        out.write(MorseTables.katakanaN);
        i += MathConstants.intTwo;
        continue;
      }

      // Skip standalone apostrophes/right quotes used as syllable boundaries.
      if (_isApostrophe(ch)) {
        i += MathConstants.intOne;
        continue;
      }

      // Prolonged sound mark from macron expansion or explicit hyphen after kana.
      if (ch == MorseTables.romajiHyphen) {
        if (out.isNotEmpty) {
          out.write(MorseTables.katakanaProlongedSoundMark);
        }
        i += MathConstants.intOne;
        continue;
      }

      // Special Hepburn sokuon 'tch' -> small tsu + 'ch...'
      if (i + MathConstants.intThree <= len &&
          expanded.substring(i, i + MathConstants.intThree) ==
              MorseTables.romajiTchPrefix) {
        out.write(MorseTables.katakanaSmallTsu);
        i += MathConstants.intOne;
        continue;
      }

      // Double consonants (except 'n') -> small tsu.
      if (i + MathConstants.intOne < len &&
          expanded[i + MathConstants.intOne] == ch &&
          ch != MorseTables.romajiCharN &&
          MorseTables.romajiSokuonConsonants.contains(ch)) {
        out.write(MorseTables.katakanaSmallTsu);
        i += MathConstants.intOne;
        continue;
      }

      // Match longest romaji token (3, 2, then 1 char).
      final int maxChunk = (len - i >= MathConstants.intThree)
          ? MathConstants.intThree
          : (len - i);
      bool matched = false;
      for (int size = maxChunk; size >= MathConstants.intOne; size--) {
        final String token = expanded.substring(i, i + size);
        final String? kana = MorseTables.romajiToKatakanaMap[token];
        if (kana != null) {
          out.write(kana);
          i += size;
          matched = true;
          break;
        }
      }
      if (matched) {
        continue;
      }

      // Standalone 'n' before non-vowel, non-'y', or end of string -> katakana N.
      if (ch == MorseTables.romajiCharN) {
        final bool hasNext = i + MathConstants.intOne < len;
        if (!hasNext) {
          out.write(MorseTables.katakanaN);
          i += MathConstants.intOne;
          continue;
        }
        final String nextCh = expanded[i + MathConstants.intOne];
        if (!MorseTables.romajiVowels.contains(nextCh) &&
            nextCh != MorseTables.romajiCharY) {
          out.write(MorseTables.katakanaN);
          i += MathConstants.intOne;
          continue;
        }
      }

      out.write(ch);
      i += MathConstants.intOne;
    }

    return out.toString();
  }

  /// Returns true if [text] contains any CJK Kanji code points.
  static bool containsKanji(String text) {
    for (int i = 0; i < text.length; i++) {
      final int code = text.codeUnitAt(i);
      if ((code >= MorseTables.kanjiStartCodeUnit &&
              code <= MorseTables.kanjiEndCodeUnit) ||
          (code >= MorseTables.cjkExtAStartCodeUnit &&
              code <= MorseTables.cjkExtAEndCodeUnit) ||
          code == MorseTables.kanjiIterationMarkCodeUnit) {
        return true;
      }
    }
    return false;
  }

  /// Returns true if [text] contains any Hiragana or Katakana code points.
  static bool containsKana(String text) {
    for (int i = 0; i < text.length; i++) {
      final int code = text.codeUnitAt(i);
      if ((code >= MorseTables.hiraganaStartCodeUnit &&
              code <= MorseTables.hiraganaEndCodeUnit) ||
          (code >= MorseTables.katakanaStartCodeUnit &&
              code <= MorseTables.katakanaEndCodeUnit)) {
        return true;
      }
    }
    return false;
  }

  /// Returns unique characters in [text] that cannot be encoded in Wabun Morse.
  static List<String> findUnencodableWabunChars(String text) {
    final String trimmed = text.trim();
    if (trimmed.isEmpty) {
      return const <String>[];
    }
    return MorseEncoder.encode(
      text: trimmed,
      language: MorseLanguage.japanese,
    ).unsupportedChars;
  }

  /// Strips common accented Latin diacritics for ASCII International Morse TX.
  static String stripLatinDiacritics(String text) {
    if (text.isEmpty) {
      return '';
    }
    final StringBuffer out = StringBuffer();
    for (int i = 0; i < text.length; i++) {
      final String ch = text[i];
      out.write(TranslationConstants.latinDiacriticMap[ch] ?? ch);
    }
    return out.toString();
  }

  static String _expandMacrons(String input) {
    final StringBuffer buffer = StringBuffer();
    for (int i = 0; i < input.length; i++) {
      final String ch = input[i];
      buffer.write(MorseTables.romajiMacronExpansionMap[ch] ?? ch);
    }
    return buffer.toString();
  }

  static bool _isApostrophe(String ch) {
    return ch == MorseTables.romajiApostrophe ||
        ch == MorseTables.romajiRightQuote;
  }
}

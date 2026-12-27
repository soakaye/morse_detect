import 'package:flutter_test/flutter_test.dart';
import 'package:morse_detect/models/morse_language.dart';
import 'package:morse_detect/services/morse/abbreviation_repository.dart';
import 'package:morse_detect/services/morse/abbreviation_service.dart';

import '../test_constants.dart';

void main() {
  group('AbbreviationService', () {
    final defaults = AbbreviationRepository.buildDefaults();

    test('expands English CW abbreviations and Q-codes with annotations', () {
      final result = AbbreviationService.expand(
        text: TestConstants.abbrevSampleEnglish,
        language: MorseLanguage.english,
        entries: defaults,
      );

      expect(result.hasMatches, isTrue);
      expect(
        result.expandedSentence.toLowerCase(),
        contains(TestConstants.abbrevExpectedEnglishSub),
      );
      expect(
        result.expandedSentence.toLowerCase(),
        contains(TestConstants.abbrevExpectedEnglish73),
      );
      expect(result.matches.length, greaterThanOrEqualTo(3));
    });

    test('expands Japanese Wabun CW abbreviations with annotations', () {
      final result = AbbreviationService.expand(
        text: TestConstants.abbrevSampleJapanese,
        language: MorseLanguage.japanese,
        entries: defaults,
      );

      expect(result.hasMatches, isTrue);
      expect(
        result.expandedSentence,
        contains(TestConstants.abbrevExpectedJapaneseSub),
      );
      expect(result.matches.length, 3);
    });

    test('compresses English phrases into CW abbreviations longest-first', () {
      final result = AbbreviationService.compress(
        text: TestConstants.abbrevCompressEnglishInput,
        language: MorseLanguage.english,
        entries: defaults,
      );

      expect(result.hasMatches, isTrue);
      expect(
        result.compressedText,
        contains(TestConstants.abbrevCompressEnglishExpectedCode),
      );
      expect(result.compressedText, contains('QTH'));
      expect(result.compressedText, contains('73'));
    });

    test('compresses Japanese Hiragana phrases into Wabun short codes', () {
      final result = AbbreviationService.compress(
        text: TestConstants.abbrevCompressJapaneseInput,
        language: MorseLanguage.japanese,
        entries: defaults,
      );

      expect(result.hasMatches, isTrue);
      expect(
        result.compressedText,
        TestConstants.abbrevCompressJapaneseExpected,
      );
    });

    test('handles characters whose toUpperCase changes length without throwing',
        () {
      final result = AbbreviationService.compress(
        text: 'ß ありがとう',
        language: MorseLanguage.japanese,
        entries: defaults,
      );

      expect(result.hasMatches, isTrue);
      expect(result.compressedText, 'ß アリ');
    });
  });
}

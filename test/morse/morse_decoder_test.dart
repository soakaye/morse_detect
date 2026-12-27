import 'package:flutter_test/flutter_test.dart';
import 'package:morse_detect/constants/morse_tables.dart';
import 'package:morse_detect/models/pulse_event.dart';
import 'package:morse_detect/services/morse/morse_decoder.dart';
import 'package:morse_detect/services/morse/pulse_extractor.dart';

import '../test_constants.dart';

PulseClassificationResult _fromPattern(String pattern) {
  final List<List<String>> words = <List<String>>[];
  List<String> currentWord = <String>[];
  for (final String token in pattern.split(TestConstants.spaceSeparator)) {
    if (token.isEmpty) {
      continue;
    }
    if (token == TestConstants.wordSlashSeparator) {
      if (currentWord.isNotEmpty) {
        words.add(currentWord);
        currentWord = <String>[];
      }
    } else {
      currentWord.add(token);
    }
  }
  if (currentWord.isNotEmpty) {
    words.add(currentWord);
  }
  return PulseClassificationResult(
    pulses: const <PulseEvent>[],
    wordGroups: words,
    effectiveDashThresholdMs: TestConstants.manualDashThresholdMs,
    effectiveCharGapMs: TestConstants.manualCharGapMs,
    effectiveWordGapMs: TestConstants.manualWordGapMs,
    estimatedWpm: 0.0,
  );
}

void main() {
  group('MorseDecoder', () {
    test('decodes International Morse words accurately', () {
      final result = MorseDecoder.decode(_fromPattern(TestConstants.patternHiThere));
      expect(result.internationalGrouped, TestConstants.expectedHiThere);
    });

    test('decodes Japanese Wabun basic katakana sequence', () {
      final result =
          MorseDecoder.decode(_fromPattern(TestConstants.patternWabunIroha));
      expect(result.wabunComposed, TestConstants.expectedWabunIroha);
    });

    test('composes Japanese Wabun dakuten and handakuten diacritics', () {
      final gakkou =
          MorseDecoder.decode(_fromPattern(TestConstants.patternWabunGakkou));
      expect(gakkou.wabunComposed, TestConstants.expectedWabunGakkouComposed);

      final panda =
          MorseDecoder.decode(_fromPattern(TestConstants.patternWabunPanda));
      expect(panda.wabunComposed, TestConstants.expectedWabunPandaComposed);

      final vu = MorseDecoder.decode(_fromPattern(TestConstants.patternWabunVu));
      expect(vu.wabunComposed, TestConstants.expectedWabunVuComposed);
    });

    test('falls back to unknown marker for unrecognized patterns', () {
      final result =
          MorseDecoder.decode(_fromPattern(TestConstants.patternUnknown));
      expect(result.internationalGrouped, MorseTables.unknownSymbol);
      expect(result.wabunComposed, MorseTables.unknownSymbol);
    });
  });
}

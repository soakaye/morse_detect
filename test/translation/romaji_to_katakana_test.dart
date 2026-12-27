import 'package:flutter_test/flutter_test.dart';
import 'package:morse_detect/models/morse_language.dart';
import 'package:morse_detect/services/morse/morse_encoder.dart';
import 'package:morse_detect/services/translation/romaji_to_katakana.dart';

void main() {
  group('RomajiToKatakana', () {
    test('converts Hepburn syllables, macrons, sokuon, and apostrophe n', () {
      expect(RomajiToKatakana.convert('Tōkyō'), 'トーキョー');
      expect(RomajiToKatakana.convert('gakkou'), 'ガッコウ');
      expect(RomajiToKatakana.convert('matcha'), 'マッチャ');
      expect(RomajiToKatakana.convert("kon'nichiwa"), 'コンニチワ');
      expect(RomajiToKatakana.convert('arigatou'), 'アリガトウ');
      expect(RomajiToKatakana.convert('sanpo'), 'サンポ');
      expect(RomajiToKatakana.convert('shinkansen'), 'シンカンセン');
      expect(RomajiToKatakana.convert('konbanwa, genki.'), 'コンバンワ、 ゲンキ。');
    });

    test('preserves digits and spaces and encodes cleanly to Wabun Morse', () {
      final String kana = RomajiToKatakana.convert('arigatou 73');
      expect(kana, 'アリガトウ 73');

      final encoded = MorseEncoder.encode(
        text: kana,
        language: MorseLanguage.japanese,
      );
      expect(encoded.hasPulses, isTrue);
      expect(encoded.unsupportedChars, isEmpty);
    });

    test('detects Kanji and unencodable Wabun characters', () {
      expect(RomajiToKatakana.containsKanji('東京'), isTrue);
      expect(RomajiToKatakana.containsKanji('日々'), isTrue);
      expect(RomajiToKatakana.containsKanji('トウキョウ'), isFalse);
      expect(RomajiToKatakana.containsKanji('HELLO'), isFalse);

      expect(
        RomajiToKatakana.findUnencodableWabunChars('東京'),
        <String>['東', '京'],
      );
      expect(
        RomajiToKatakana.findUnencodableWabunChars('トーキョー'),
        isEmpty,
      );
    });

    test('strips accented Latin diacritics for ASCII International Morse', () {
      expect(
        RomajiToKatakana.stripLatinDiacritics('café naïve Über Straße ÆON œ'),
        'cafe naive Uber Strasse AEON oe',
      );
      expect(RomajiToKatakana.stripLatinDiacritics(''), '');
    });
  });
}

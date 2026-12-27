import 'dart:math' as math;
import 'dart:typed_data';

import '../../constants/math_constants.dart';
import '../../constants/morse_tables.dart';
import '../../constants/transmit_constants.dart';
import '../../models/encoded_morse_sequence.dart';
import '../../models/morse_language.dart';
import '../audio/wav_codec.dart';
import 'abbreviation_service.dart';

/// Encodes English or Japanese (Hiragana/Katakana) text into Morse dot/dash
/// patterns, visual pulse timelines, and raised-cosine CW audio WAV waveforms.
abstract final class MorseEncoder {
  static final Map<String, String> _reverseIntlMap = _buildReverseMap(
    MorseTables.intlMorseMap,
  );
  static final Map<String, String> _reverseWabunMap = _buildReverseMap(
    MorseTables.wabunMorseMap,
  );
  static final Map<String, String> _dakutenDecomposeMap = _buildReverseMap(
    MorseTables.dakutenCompositionMap,
  );
  static final Map<String, String> _handakutenDecomposeMap = _buildReverseMap(
    MorseTables.handakutenCompositionMap,
  );
  static final RegExp _whitespaceRegex =
      RegExp(MorseTables.whitespaceSplitPattern);

  /// Normalizes [text] into characters directly present in the target Morse map.
  static String normalizeForMorse(String text, MorseLanguage language) {
    final String trimmed = text.trim();
    if (trimmed.isEmpty) {
      return '';
    }
    if (language == MorseLanguage.english) {
      return trimmed.toUpperCase();
    }

    final String kana = AbbreviationService.normalizeJapaneseKana(trimmed);
    final StringBuffer decomposed = StringBuffer();
    for (int i = 0; i < kana.length; i++) {
      final String ch = kana[i];
      final String? voicedBase = _dakutenDecomposeMap[ch];
      if (voicedBase != null) {
        decomposed.write(voicedBase);
        decomposed.write(MorseTables.dakutenMark);
        continue;
      }
      final String? semiVoicedBase = _handakutenDecomposeMap[ch];
      if (semiVoicedBase != null) {
        decomposed.write(semiVoicedBase);
        decomposed.write(MorseTables.handakutenMark);
        continue;
      }
      decomposed.write(ch.toUpperCase());
    }
    return decomposed.toString();
  }

  /// Encodes [text] into an [EncodedMorseSequence] with synthesized CW audio.
  static EncodedMorseSequence encode({
    required String text,
    required MorseLanguage language,
    double carrierHz = TransmitConstants.defaultTxFreqHz,
    double wpm = TransmitConstants.defaultTxWpm,
    int sampleRateHz = TransmitConstants.txSampleRateHz,
  }) {
    final String normalized = normalizeForMorse(text, language);
    final Map<String, String> table = language == MorseLanguage.english
        ? _reverseIntlMap
        : _reverseWabunMap;

    final double safeWpm = wpm.clamp(
      TransmitConstants.minTxWpm,
      TransmitConstants.maxTxWpm,
    );
    final double dotSec =
        TransmitConstants.parisDotDurationNumeratorSec / safeWpm;
    const double paddingSec = TransmitConstants.txPaddingSec;

    final List<String> words = normalized
        .split(_whitespaceRegex)
        .where((String w) => w.isNotEmpty)
        .toList();

    final List<String> patternWords = <String>[];
    final List<TransmitPulse> pulses = <TransmitPulse>[];
    final List<String> unsupported = <String>[];
    final Set<String> seenUnsupported = <String>{};

    double cursorSec = paddingSec;
    int globalCharIndex = 0;
    bool hasEmittedWord = false;

    for (final String word in words) {
      final List<String> wordPatterns = <String>[];
      bool hasEmittedCharInWord = false;

      for (int charIdx = 0; charIdx < word.length; charIdx++) {
        final String ch = word[charIdx];
        final String? code = table[ch];
        if (code == null) {
          if (seenUnsupported.add(ch)) {
            unsupported.add(ch);
          }
          continue;
        }

        if (hasEmittedCharInWord) {
          cursorSec += dotSec * TransmitConstants.charGapUnits;
        } else if (hasEmittedWord) {
          cursorSec += dotSec * TransmitConstants.wordGapUnits;
        }

        for (int symIdx = 0; symIdx < code.length; symIdx++) {
          final String symbol = code[symIdx];
          final bool isDash = symbol == MorseTables.dashSymbol;
          final double durSec = isDash
              ? dotSec * TransmitConstants.dashUnits
              : dotSec;
          pulses.add(
            TransmitPulse(
              startSec: cursorSec,
              endSec: cursorSec + durSec,
              symbol: symbol,
              isDash: isDash,
              charIndex: globalCharIndex,
            ),
          );
          cursorSec += durSec;
          if (symIdx < code.length - MathConstants.intOne) {
            cursorSec += dotSec * TransmitConstants.intraCharGapUnits;
          }
        }

        wordPatterns.add(code);
        hasEmittedCharInWord = true;
        hasEmittedWord = true;
        globalCharIndex += MathConstants.intOne;
      }

      if (wordPatterns.isNotEmpty) {
        patternWords.add(wordPatterns.join(MorseTables.charSeparator));
      }
    }

    final String formattedPattern =
        patternWords.join(MorseTables.wordDisplaySeparator);
    final double totalDurationSec =
        pulses.isEmpty ? 0.0 : cursorSec + paddingSec;
    final int sampleCount = (totalDurationSec * sampleRateHz).ceil();
    final Float64List pcmSamples = Float64List(sampleCount);

    final int rampSamples = math.max(
      MathConstants.intOne,
      (TransmitConstants.txEdgeRampSec * sampleRateHz).round(),
    );

    for (final TransmitPulse pulse in pulses) {
      final int startIdx = math.max(0, (pulse.startSec * sampleRateHz).round());
      final int endIdx =
          math.min(sampleCount, (pulse.endSec * sampleRateHz).round());
      final int len = endIdx - startIdx;
      for (int i = 0; i < len; i++) {
        double env = MathConstants.doubleOne;
        if (i < rampSamples) {
          env = MathConstants.doubleHalf *
              (MathConstants.doubleOne -
                  math.cos(math.pi * i / rampSamples));
        } else if (len - MathConstants.intOne - i < rampSamples) {
          final int tail = len - MathConstants.intOne - i;
          env = MathConstants.doubleHalf *
              (MathConstants.doubleOne -
                  math.cos(math.pi * tail / rampSamples));
        }
        final int globalIdx = startIdx + i;
        final double t = globalIdx / sampleRateHz;
        pcmSamples[globalIdx] = TransmitConstants.txAmplitude *
            env *
            math.sin(MathConstants.twoPi * carrierHz * t);
      }
    }

    final Uint8List wavBytes = WavCodec.encodeMonoPcm16(
      pcmSamples,
      sampleRateHz,
    );

    return EncodedMorseSequence(
      sourceText: text,
      normalizedText: normalized,
      formattedPattern: formattedPattern,
      pulses: pulses,
      totalDurationSec: totalDurationSec,
      wavBytes: wavBytes,
      pcmSamples: pcmSamples,
      sampleRateHz: sampleRateHz,
      carrierHz: carrierHz,
      wpm: safeWpm,
      unsupportedChars: unsupported,
    );
  }

  static Map<String, String> _buildReverseMap(Map<String, String> source) {
    final Map<String, String> reversed = <String, String>{};
    for (final MapEntry<String, String> entry in source.entries) {
      reversed.putIfAbsent(entry.value, () => entry.key);
    }
    return reversed;
  }
}

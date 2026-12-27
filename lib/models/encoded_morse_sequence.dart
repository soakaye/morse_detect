import 'dart:typed_data';

/// Single synthesized CW tone-ON interval used to synchronize visual lamp flash.
class TransmitPulse {
  /// Creates a [TransmitPulse].
  const TransmitPulse({
    required this.startSec,
    required this.endSec,
    required this.symbol,
    required this.isDash,
    required this.charIndex,
  });

  /// Tone start offset in seconds from beginning of transmission.
  final double startSec;

  /// Tone end offset in seconds from beginning of transmission.
  final double endSec;

  /// Dot or dash symbol string.
  final String symbol;

  /// Whether this interval is a dash.
  final bool isDash;

  /// Character index in the normalized source string.
  final int charIndex;
}

/// Complete encoded Morse transmission bundle with audio PCM, WAV, and timings.
class EncodedMorseSequence {
  /// Creates an [EncodedMorseSequence].
  const EncodedMorseSequence({
    required this.sourceText,
    required this.normalizedText,
    required this.formattedPattern,
    required this.pulses,
    required this.totalDurationSec,
    required this.wavBytes,
    required this.pcmSamples,
    required this.sampleRateHz,
    required this.carrierHz,
    required this.wpm,
    required this.unsupportedChars,
  });

  /// Original input text supplied to the encoder.
  final String sourceText;

  /// Normalized text actually encoded (uppercase ASCII or Wabun katakana).
  final String normalizedText;

  /// Human-readable dot/dash pattern separated by spaces and word slashes.
  final String formattedPattern;

  /// Ordered list of tone-ON intervals driving visual lamp synchronization.
  final List<TransmitPulse> pulses;

  /// Total duration of the synthesized transmission audio in seconds.
  final double totalDurationSec;

  /// Encoded 16-bit mono PCM WAV bytes ready for playback or export.
  final Uint8List wavBytes;

  /// Normalized mono floating-point PCM samples in [-1.0, 1.0].
  final Float64List pcmSamples;

  /// Audio sample rate in Hertz.
  final int sampleRateHz;

  /// CW tone frequency in Hertz.
  final double carrierHz;

  /// Encoding speed in words per minute (PARIS standard).
  final double wpm;

  /// Characters that could not be mapped in the selected Morse table.
  final List<String> unsupportedChars;

  /// Returns true when at least one tone pulse was encoded.
  bool get hasPulses => pulses.isNotEmpty;
}

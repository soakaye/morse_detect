import 'dart:typed_data';

import '../constants/ui_strings.dart';
import 'morse_decode_result.dart';
import 'pulse_event.dart';
import 'waveform_plot_data.dart';

/// Complete analysis output for a single automatically extracted Morse block.
class MorseBlockResult {
  /// Creates a [MorseBlockResult].
  const MorseBlockResult({
    required this.blockIndex,
    required this.carrierFrequencyHz,
    required this.pulses,
    required this.decodeResult,
    required this.plotData,
    required this.surroundingWavBytes,
    required this.isolatedWavBytes,
    this.surroundingWavPath,
    this.isolatedWavPath,
  });

  /// Zero-based sequential index of this block in chronological order.
  final int blockIndex;

  /// Detected or overridden carrier tone frequency in Hertz for this block.
  final double carrierFrequencyHz;

  /// Ordered list of detected Morse pulses within this block.
  final List<PulseEvent> pulses;

  /// International and Japanese Wabun Morse decoding output for this block.
  final MorseDecodeResult decodeResult;

  /// Decimated waveform, envelope, and spectrogram plot data for this block.
  final WaveformPlotData plotData;

  /// Encoded 16-bit mono WAV bytes for this block's surrounding window.
  final Uint8List surroundingWavBytes;

  /// Encoded 16-bit mono WAV bytes for this block's bandpass-isolated audio.
  final Uint8List isolatedWavBytes;

  /// Temporary file path for playing the surrounding audio clip.
  final String? surroundingWavPath;

  /// Temporary file path for playing/exporting the isolated Morse audio clip.
  final String? isolatedWavPath;

  /// Returns a copy with updated block index.
  MorseBlockResult withBlockIndex(int nextIndex) {
    return MorseBlockResult(
      blockIndex: nextIndex,
      carrierFrequencyHz: carrierFrequencyHz,
      pulses: pulses,
      decodeResult: decodeResult,
      plotData: plotData,
      surroundingWavBytes: surroundingWavBytes,
      isolatedWavBytes: isolatedWavBytes,
      surroundingWavPath: surroundingWavPath,
      isolatedWavPath: isolatedWavPath,
    );
  }

  /// Returns a copy with attached temporary WAV file paths.
  MorseBlockResult withAudioPaths({
    String? surroundingWavPath,
    String? isolatedWavPath,
  }) {
    return MorseBlockResult(
      blockIndex: blockIndex,
      carrierFrequencyHz: carrierFrequencyHz,
      pulses: pulses,
      decodeResult: decodeResult,
      plotData: plotData,
      surroundingWavBytes: surroundingWavBytes,
      isolatedWavBytes: isolatedWavBytes,
      surroundingWavPath: surroundingWavPath ?? this.surroundingWavPath,
      isolatedWavPath: isolatedWavPath ?? this.isolatedWavPath,
    );
  }

  /// Serializes this block to a JSON-compatible map.
  Map<String, Object> toJson() {
    return <String, Object>{
      UiStrings.jsonKeyBlockIndex: blockIndex,
      UiStrings.jsonKeyCarrierFrequencyHz: carrierFrequencyHz,
      UiStrings.jsonKeyWindowStartSec: plotData.windowStartSec,
      UiStrings.jsonKeyWindowEndSec: plotData.windowEndSec,
      UiStrings.jsonKeySignalStartSec: plotData.signalStartSec,
      UiStrings.jsonKeySignalEndSec: plotData.signalEndSec,
      UiStrings.jsonKeyEstimatedWpm: decodeResult.estimatedWpm,
      UiStrings.jsonKeyDashThresholdMs: decodeResult.effectiveDashThresholdMs,
      UiStrings.jsonKeyCharGapMs: decodeResult.effectiveCharGapMs,
      UiStrings.jsonKeyWordGapMs: decodeResult.effectiveWordGapMs,
      UiStrings.jsonKeyMorsePattern: decodeResult.formattedPattern,
      UiStrings.jsonKeyInternationalGrouped: decodeResult.internationalGrouped,
      UiStrings.jsonKeyInternationalJoined: decodeResult.internationalJoined,
      UiStrings.jsonKeyWabunComposed: decodeResult.wabunComposed,
      UiStrings.jsonKeyWabunRawGrouped: decodeResult.wabunRawGrouped,
      UiStrings.jsonKeyWabunJoined: decodeResult.wabunJoined,
      UiStrings.jsonKeyPulses: pulses
          .map((PulseEvent pulse) => pulse.toJson())
          .toList(growable: false),
    };
  }
}

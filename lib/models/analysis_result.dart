import 'dart:typed_data';

import '../constants/ui_strings.dart';
import 'morse_decode_result.dart';
import 'pulse_event.dart';
import 'waveform_plot_data.dart';

/// Complete output of a Morse audio signal analysis run.
class AnalysisResult {
  /// Creates an [AnalysisResult].
  const AnalysisResult({
    required this.sourceLabel,
    required this.sampleRateHz,
    required this.carrierFrequencyHz,
    required this.pulses,
    required this.decodeResult,
    required this.plotData,
    required this.surroundingWavBytes,
    required this.isolatedWavBytes,
    this.surroundingWavPath,
    this.isolatedWavPath,
  });

  /// Human-readable name or URL of the analyzed audio source.
  final String sourceLabel;

  /// Audio sample rate in Hertz.
  final int sampleRateHz;

  /// Detected or overridden carrier tone frequency in Hertz.
  final double carrierFrequencyHz;

  /// Ordered list of detected Morse pulses.
  final List<PulseEvent> pulses;

  /// International and Japanese Wabun Morse decoding output.
  final MorseDecodeResult decodeResult;

  /// Decimated waveform, envelope, and spectrogram plot data.
  final WaveformPlotData plotData;

  /// Encoded 16-bit mono WAV bytes for the surrounding audio window.
  final Uint8List surroundingWavBytes;

  /// Encoded 16-bit mono WAV bytes for the bandpass-isolated Morse audio.
  final Uint8List isolatedWavBytes;

  /// Temporary file path for playing the surrounding audio clip.
  final String? surroundingWavPath;

  /// Temporary file path for playing/exporting the isolated Morse audio clip.
  final String? isolatedWavPath;

  /// Returns a copy with attached temporary WAV file paths.
  AnalysisResult withAudioPaths({
    String? surroundingWavPath,
    String? isolatedWavPath,
  }) {
    return AnalysisResult(
      sourceLabel: sourceLabel,
      sampleRateHz: sampleRateHz,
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

  /// Serializes the analysis report to a JSON-compatible map.
  Map<String, Object> toJson() {
    return <String, Object>{
      UiStrings.jsonKeySourceLabel: sourceLabel,
      UiStrings.jsonKeySampleRateHz: sampleRateHz,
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

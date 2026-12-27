import 'dart:typed_data';

import '../constants/math_constants.dart';
import '../constants/ui_strings.dart';
import 'morse_block_result.dart';
import 'morse_decode_result.dart';
import 'pulse_event.dart';
import 'waveform_plot_data.dart';

/// Complete output of a Morse audio signal analysis run across one or more
/// automatically extracted blocks.
class AnalysisResult {
  /// Creates a single-block or explicit-blocks [AnalysisResult].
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
    this.blocks = const <MorseBlockResult>[],
    this.totalDurationSec = 0.0,
    this.baseOffsetSeconds = 0.0,
  });

  /// Constructs an [AnalysisResult] from a non-empty list of chronological
  /// [blocks], mirroring the first block onto legacy primary-block fields.
  factory AnalysisResult.fromBlocks({
    required String sourceLabel,
    required int sampleRateHz,
    required double totalDurationSec,
    double baseOffsetSeconds = 0.0,
    required List<MorseBlockResult> blocks,
  }) {
    final MorseBlockResult primary = blocks.first;
    return AnalysisResult(
      sourceLabel: sourceLabel,
      sampleRateHz: sampleRateHz,
      carrierFrequencyHz: primary.carrierFrequencyHz,
      pulses: primary.pulses,
      decodeResult: primary.decodeResult,
      plotData: primary.plotData,
      surroundingWavBytes: primary.surroundingWavBytes,
      isolatedWavBytes: primary.isolatedWavBytes,
      surroundingWavPath: primary.surroundingWavPath,
      isolatedWavPath: primary.isolatedWavPath,
      blocks: List<MorseBlockResult>.unmodifiable(blocks),
      totalDurationSec: totalDurationSec,
      baseOffsetSeconds: baseOffsetSeconds,
    );
  }

  /// Human-readable name or URL of the analyzed audio source.
  final String sourceLabel;

  /// Audio sample rate in Hertz.
  final int sampleRateHz;

  /// Primary block carrier tone frequency in Hertz.
  final double carrierFrequencyHz;

  /// Primary block ordered list of detected Morse pulses.
  final List<PulseEvent> pulses;

  /// Primary block International and Japanese Wabun Morse decoding output.
  final MorseDecodeResult decodeResult;

  /// Primary block decimated waveform, envelope, and spectrogram plot data.
  final WaveformPlotData plotData;

  /// Primary block encoded 16-bit mono WAV bytes for the surrounding window.
  final Uint8List surroundingWavBytes;

  /// Primary block encoded 16-bit mono WAV bytes for isolated Morse audio.
  final Uint8List isolatedWavBytes;

  /// Primary block temporary file path for playing surrounding audio clip.
  final String? surroundingWavPath;

  /// Primary block temporary file path for playing/exporting isolated audio.
  final String? isolatedWavPath;

  /// Ordered chronological list of extracted Morse signal blocks.
  final List<MorseBlockResult> blocks;

  /// Full input audio buffer duration in seconds.
  final double totalDurationSec;

  /// Base timestamp offset of the analyzed audio buffer in seconds.
  final double baseOffsetSeconds;

  /// Effective list of blocks, falling back to a single synthesized block if
  /// constructed via the legacy single-block constructor.
  List<MorseBlockResult> get effectiveBlocks {
    if (blocks.isNotEmpty) {
      return blocks;
    }
    return <MorseBlockResult>[
      MorseBlockResult(
        blockIndex: 0,
        carrierFrequencyHz: carrierFrequencyHz,
        pulses: pulses,
        decodeResult: decodeResult,
        plotData: plotData,
        surroundingWavBytes: surroundingWavBytes,
        isolatedWavBytes: isolatedWavBytes,
        surroundingWavPath: surroundingWavPath,
        isolatedWavPath: isolatedWavPath,
      ),
    ];
  }

  /// Total number of extracted blocks.
  int get blockCount => effectiveBlocks.length;

  /// Returns true when more than one Morse block was extracted.
  bool get hasMultipleBlocks => blockCount > MathConstants.intOne;

  /// Returns the block at [index], clamping safely into valid bounds.
  MorseBlockResult blockAt(int index) {
    final List<MorseBlockResult> list = effectiveBlocks;
    final int safeIndex = index.clamp(0, list.length - MathConstants.intOne);
    return list[safeIndex];
  }

  /// Combined Morse dot/dash patterns across all blocks separated by newlines.
  String get combinedMorsePattern => effectiveBlocks
      .map((MorseBlockResult b) => b.decodeResult.formattedPattern)
      .where((String text) => text.isNotEmpty)
      .join(UiStrings.newlineSeparator);

  /// Combined International Morse decoded text across all blocks.
  String get combinedInternational => effectiveBlocks
      .map((MorseBlockResult b) => b.decodeResult.internationalGrouped)
      .where((String text) => text.isNotEmpty)
      .join(UiStrings.newlineSeparator);

  /// Combined Japanese Wabun decoded text across all blocks.
  String get combinedWabun => effectiveBlocks
      .map((MorseBlockResult b) => b.decodeResult.wabunComposed)
      .where((String text) => text.isNotEmpty)
      .join(UiStrings.newlineSeparator);

  /// Returns a copy with attached temporary WAV file paths for the primary block.
  AnalysisResult withAudioPaths({
    String? surroundingWavPath,
    String? isolatedWavPath,
  }) {
    final List<MorseBlockResult> updated = effectiveBlocks
        .map(
          (MorseBlockResult block) => block.blockIndex == 0
              ? block.withAudioPaths(
                  surroundingWavPath: surroundingWavPath,
                  isolatedWavPath: isolatedWavPath,
                )
              : block,
        )
        .toList(growable: false);
    return AnalysisResult.fromBlocks(
      sourceLabel: sourceLabel,
      sampleRateHz: sampleRateHz,
      totalDurationSec: totalDurationSec > 0.0
          ? totalDurationSec
          : plotData.windowDurationSec,
      baseOffsetSeconds: baseOffsetSeconds,
      blocks: updated,
    );
  }

  /// Returns a copy with attached temporary WAV file paths for every block.
  AnalysisResult withBlockAudioPaths(
    List<({String? surroundingPath, String? isolatedPath})> paths,
  ) {
    final List<MorseBlockResult> list = effectiveBlocks;
    final List<MorseBlockResult> updated = <MorseBlockResult>[];
    for (int i = 0; i < list.length; i++) {
      if (i < paths.length) {
        updated.add(
          list[i].withAudioPaths(
            surroundingWavPath: paths[i].surroundingPath,
            isolatedWavPath: paths[i].isolatedPath,
          ),
        );
      } else {
        updated.add(list[i]);
      }
    }
    return AnalysisResult.fromBlocks(
      sourceLabel: sourceLabel,
      sampleRateHz: sampleRateHz,
      totalDurationSec: totalDurationSec > 0.0
          ? totalDurationSec
          : plotData.windowDurationSec,
      baseOffsetSeconds: baseOffsetSeconds,
      blocks: updated,
    );
  }

  /// Serializes the multi-block analysis report to a JSON-compatible map.
  Map<String, Object> toJson() {
    final List<MorseBlockResult> list = effectiveBlocks;
    return <String, Object>{
      UiStrings.jsonKeySourceLabel: sourceLabel,
      UiStrings.jsonKeySampleRateHz: sampleRateHz,
      UiStrings.jsonKeyTotalDurationSec: totalDurationSec > 0.0
          ? totalDurationSec
          : plotData.windowDurationSec,
      UiStrings.jsonKeyBaseOffsetSec: baseOffsetSeconds,
      UiStrings.jsonKeyBlockCount: list.length,
      UiStrings.jsonKeyCombinedMorsePattern: combinedMorsePattern,
      UiStrings.jsonKeyCombinedInternational: combinedInternational,
      UiStrings.jsonKeyCombinedWabun: combinedWabun,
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
      UiStrings.jsonKeyBlocks: list
          .map((MorseBlockResult block) => block.toJson())
          .toList(growable: false),
    };
  }
}

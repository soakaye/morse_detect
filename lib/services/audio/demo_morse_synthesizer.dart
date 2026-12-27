import 'dart:math' as math;
import 'dart:typed_data';

import '../../constants/audio_constants.dart';
import '../../constants/math_constants.dart';
import '../../constants/morse_tables.dart';
import '../../constants/signal_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/audio_buffer.dart';
import '../../models/morse_language.dart';

/// Built-in synthetic demo signal presets available in debug builds.
enum DemoSamplePreset {
  /// Two-block QSO mixing International and Japanese Wabun with interference.
  wabunAndIntlQso,

  /// Single clean International Morse block (`TNX QTH TOKYO 73`).
  internationalOnly,

  /// Single clean Japanese Wabun Morse block.
  wabunOnly,

  /// Short SOS pattern mixed with continuous interfering tone.
  sosWithInterference,
}

/// Selectable demo audio entry backed by either a built-in synthesizer preset
/// or a real audio file bundled under `assets/demo/`.
class DemoSampleOption {
  /// Creates a [DemoSampleOption].
  const DemoSampleOption({
    required this.id,
    required this.label,
    required this.sourceLabel,
    this.synthPreset,
    this.assetPath,
    this.preferredLanguage,
  });

  /// Creates an option for a bundled demo audio asset at [assetPath].
  factory DemoSampleOption.fromAssetPath(String assetPath) {
    final int slashIdx = assetPath.lastIndexOf(AudioConstants.pathSeparator);
    final String fileName = slashIdx >= 0
        ? assetPath.substring(slashIdx + MathConstants.intOne)
        : assetPath;
    return DemoSampleOption(
      id: assetPath,
      label: '${UiStrings.demoSampleAssetBadgePrefix}$fileName',
      sourceLabel: fileName,
      assetPath: assetPath,
    );
  }

  /// Unique option identifier.
  final String id;

  /// Human-readable label shown in the debug selector.
  final String label;

  /// Source label attached to the loaded [AudioBuffer].
  final String sourceLabel;

  /// Built-in synthetic preset when generated in memory.
  final DemoSamplePreset? synthPreset;

  /// Asset path under `assets/demo/` when backed by a real audio file.
  final String? assetPath;

  /// Preferred Morse decoding language when known for a preset.
  final MorseLanguage? preferredLanguage;

  /// Built-in synthesized demo options always available without external files.
  static const List<DemoSampleOption> builtInOptions = <DemoSampleOption>[
    DemoSampleOption(
      id: SignalConstants.demoPresetIdWabunIntl,
      label: UiStrings.demoSampleLabelWabunIntl,
      sourceLabel: UiStrings.demoSampleSourceLabel,
      synthPreset: DemoSamplePreset.wabunAndIntlQso,
    ),
    DemoSampleOption(
      id: SignalConstants.demoPresetIdIntl,
      label: UiStrings.demoSampleLabelIntl,
      sourceLabel: UiStrings.demoSampleSourceLabelIntl,
      synthPreset: DemoSamplePreset.internationalOnly,
      preferredLanguage: MorseLanguage.english,
    ),
    DemoSampleOption(
      id: SignalConstants.demoPresetIdWabun,
      label: UiStrings.demoSampleLabelWabun,
      sourceLabel: UiStrings.demoSampleSourceLabelWabun,
      synthPreset: DemoSamplePreset.wabunOnly,
      preferredLanguage: MorseLanguage.japanese,
    ),
    DemoSampleOption(
      id: SignalConstants.demoPresetIdSos,
      label: UiStrings.demoSampleLabelSos,
      sourceLabel: UiStrings.demoSampleSourceLabelSos,
      synthPreset: DemoSamplePreset.sosWithInterference,
      preferredLanguage: MorseLanguage.english,
    ),
  ];
}

/// Pure-Dart synthesizer producing realistic Morse demo signals for quick
/// verification across platforms.
abstract final class DemoMorseSynthesizer {
  /// Synthesizes the default 2-block multi-carrier QSO demo [AudioBuffer].
  static AudioBuffer createDemoBuffer() {
    return createBufferForPreset(DemoSamplePreset.wabunAndIntlQso);
  }

  /// Synthesizes an [AudioBuffer] for the requested [preset].
  static AudioBuffer createBufferForPreset(DemoSamplePreset preset) {
    final List<_ToneInterval> intervals = <_ToneInterval>[];
    double cursorSec = SignalConstants.demoLeadingSilenceSec;
    bool includeInterference = false;
    String sourceLabel = UiStrings.demoSampleSourceLabel;

    switch (preset) {
      case DemoSamplePreset.wabunAndIntlQso:
        cursorSec = _appendPatternIntervals(
          pattern: SignalConstants.demoBlock1MorsePattern,
          carrierHz: SignalConstants.demoCarrierHz,
          dotUnitSec: SignalConstants.demoDotUnitSec,
          startSec: cursorSec,
          out: intervals,
        );
        cursorSec += SignalConstants.demoInterBlockGapSec;
        cursorSec = _appendPatternIntervals(
          pattern: SignalConstants.demoBlock2MorsePattern,
          carrierHz: SignalConstants.demoBlock2CarrierHz,
          dotUnitSec: SignalConstants.demoDotUnitSec,
          startSec: cursorSec,
          out: intervals,
        );
        includeInterference = true;
        sourceLabel = UiStrings.demoSampleSourceLabel;
      case DemoSamplePreset.internationalOnly:
        cursorSec = _appendPatternIntervals(
          pattern: SignalConstants.demoBlock1MorsePattern,
          carrierHz: SignalConstants.demoCarrierHz,
          dotUnitSec: SignalConstants.demoDotUnitSec,
          startSec: cursorSec,
          out: intervals,
        );
        sourceLabel = UiStrings.demoSampleSourceLabelIntl;
      case DemoSamplePreset.wabunOnly:
        cursorSec = _appendPatternIntervals(
          pattern: SignalConstants.demoBlock2MorsePattern,
          carrierHz: SignalConstants.demoBlock2CarrierHz,
          dotUnitSec: SignalConstants.demoDotUnitSec,
          startSec: cursorSec,
          out: intervals,
        );
        sourceLabel = UiStrings.demoSampleSourceLabelWabun;
      case DemoSamplePreset.sosWithInterference:
        cursorSec = _appendPatternIntervals(
          pattern: SignalConstants.demoMorsePattern,
          carrierHz: SignalConstants.demoCarrierHz,
          dotUnitSec: SignalConstants.demoDotUnitSec,
          startSec: cursorSec,
          out: intervals,
        );
        includeInterference = true;
        sourceLabel = UiStrings.demoSampleSourceLabelSos;
    }

    return _synthesizeBuffer(
      intervals: intervals,
      endSec: cursorSec,
      includeInterference: includeInterference,
      sourceLabel: sourceLabel,
    );
  }

  static AudioBuffer _synthesizeBuffer({
    required List<_ToneInterval> intervals,
    required double endSec,
    required bool includeInterference,
    required String sourceLabel,
  }) {
    const int sampleRateHz = SignalConstants.demoSampleRateHz;
    final double totalDurationSec =
        endSec + SignalConstants.demoTrailingSilenceSec;
    final int sampleCount = (totalDurationSec * sampleRateHz).ceil();
    final Float64List samples = Float64List(sampleCount);
    final int rampSamples = math.max(
      MathConstants.intOne,
      (SignalConstants.demoRampSec * sampleRateHz).round(),
    );

    for (final _ToneInterval interval in intervals) {
      final int startIdx =
          math.max(0, (interval.startSec * sampleRateHz).round());
      final int endIdx =
          math.min(sampleCount, (interval.endSec * sampleRateHz).round());
      final int len = endIdx - startIdx;
      for (int i = 0; i < len; i++) {
        double env = MathConstants.doubleOne;
        if (i < rampSamples) {
          env = i / rampSamples;
        } else if (len - MathConstants.intOne - i < rampSamples) {
          env = (len - MathConstants.intOne - i) / rampSamples;
        }
        final int globalIdx = startIdx + i;
        final double t = globalIdx / sampleRateHz;
        samples[globalIdx] += SignalConstants.demoToneAmplitude *
            env *
            math.sin(MathConstants.twoPi * interval.carrierHz * t);
      }
    }

    if (includeInterference) {
      for (int i = 0; i < sampleCount; i++) {
        final double t = i / sampleRateHz;
        samples[i] += SignalConstants.demoInterferingAmplitude *
            math.sin(
              MathConstants.twoPi * SignalConstants.demoInterferingToneHz * t,
            );
      }
    }

    return AudioBuffer(
      samples: samples,
      sampleRateHz: sampleRateHz,
      sourceLabel: sourceLabel,
    );
  }

  static double _appendPatternIntervals({
    required String pattern,
    required double carrierHz,
    required double dotUnitSec,
    required double startSec,
    required List<_ToneInterval> out,
  }) {
    double cursorSec = startSec;
    final List<String> tokens = pattern
        .split(SignalConstants.demoSpaceToken)
        .where((String token) => token.isNotEmpty)
        .toList();

    for (int tokenIdx = 0; tokenIdx < tokens.length; tokenIdx++) {
      final String token = tokens[tokenIdx];
      if (token == SignalConstants.demoWordSlashToken) {
        cursorSec += dotUnitSec * MathConstants.doubleSeven;
        continue;
      }

      for (int symIdx = 0; symIdx < token.length; symIdx++) {
        final String symbol = token[symIdx];
        final double durSec = symbol == MorseTables.dashSymbol
            ? dotUnitSec * MathConstants.doubleThree
            : dotUnitSec;
        out.add(
          _ToneInterval(
            startSec: cursorSec,
            endSec: cursorSec + durSec,
            carrierHz: carrierHz,
          ),
        );
        cursorSec += durSec;
        if (symIdx < token.length - MathConstants.intOne) {
          cursorSec += dotUnitSec;
        }
      }

      if (tokenIdx < tokens.length - MathConstants.intOne &&
          tokens[tokenIdx + MathConstants.intOne] !=
              SignalConstants.demoWordSlashToken) {
        cursorSec += dotUnitSec * MathConstants.doubleThree;
      }
    }
    return cursorSec;
  }
}

class _ToneInterval {
  const _ToneInterval({
    required this.startSec,
    required this.endSec,
    required this.carrierHz,
  });
  final double startSec;
  final double endSec;
  final double carrierHz;
}

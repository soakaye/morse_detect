import 'dart:math' as math;
import 'dart:typed_data';

import '../../constants/math_constants.dart';
import '../../constants/signal_constants.dart';

/// Immutable second-order IIR biquad section normalized so a0 = 1.0.
class _BiquadSection {
  const _BiquadSection({
    required this.b0,
    required this.b1,
    required this.b2,
    required this.a1,
    required this.a2,
  });

  final double b0;
  final double b1;
  final double b2;
  final double a1;
  final double a2;
}

/// Complex number helper used solely for analog-to-digital pole mapping.
class _Complex {
  const _Complex(this.re, this.im);

  final double re;
  final double im;

  _Complex operator +(_Complex other) => _Complex(re + other.re, im + other.im);
  _Complex operator -(_Complex other) => _Complex(re - other.re, im - other.im);
  _Complex operator *(_Complex other) =>
      _Complex(re * other.re - im * other.im, re * other.im + im * other.re);

  _Complex operator /(_Complex other) {
    final double denom = other.re * other.re + other.im * other.im;
    return _Complex(
      (re * other.re + im * other.im) / denom,
      (im * other.re - re * other.im) / denom,
    );
  }

  _Complex scale(double factor) => _Complex(re * factor, im * factor);

  double get absSquared => re * re + im * im;
  double get abs => math.sqrt(absSquared);

  _Complex sqrt() {
    final double r = abs;
    final double realPart = math.sqrt(
      math.max(0.0, (r + re) * MathConstants.doubleHalf),
    );
    final double imagMag = math.sqrt(
      math.max(0.0, (r - re) * MathConstants.doubleHalf),
    );
    final double imagPart = im < 0.0 ? -imagMag : imagMag;
    return _Complex(realPart, imagPart);
  }
}

/// Fourth-order Butterworth bandpass filter implemented as stable biquad SOS
/// sections with zero-phase forward-backward filtering (filtfilt).
abstract final class ButterworthFilter {
  /// Applies a zero-phase 4th-order Butterworth bandpass filter over
  /// [[lowCutHz], [highCutHz]] to [signal].
  static Float64List bandpassFiltfilt({
    required Float64List signal,
    required int sampleRateHz,
    required double lowCutHz,
    required double highCutHz,
  }) {
    if (signal.length < SignalConstants.minAnalysisSamples) {
      return Float64List.fromList(signal);
    }

    final double nyquistHz = sampleRateHz / MathConstants.doubleTwo;
    final double clampedLow = lowCutHz.clamp(
      SignalConstants.nyquistSafetyMarginHz,
      nyquistHz - SignalConstants.nyquistSafetyMarginHz,
    );
    final double clampedHigh = highCutHz.clamp(
      clampedLow + MathConstants.doubleOne,
      nyquistHz - SignalConstants.nyquistSafetyMarginHz,
    );

    final List<_BiquadSection> sections = _designBandpassSections(
      lowNorm: clampedLow / nyquistHz,
      highNorm: clampedHigh / nyquistHz,
    );

    return _applyZeroPhaseFiltfilt(signal, sections);
  }

  /// Applies a zero-phase 4th-order Butterworth high-pass filter at [cutoffHz].
  static Float64List highpassFiltfilt({
    required Float64List signal,
    required int sampleRateHz,
    required double cutoffHz,
  }) {
    if (signal.length < SignalConstants.minAnalysisSamples || cutoffHz <= 0.0) {
      return Float64List.fromList(signal);
    }

    final double nyquistHz = sampleRateHz / MathConstants.doubleTwo;
    final double clampedCutoff = cutoffHz.clamp(
      SignalConstants.minPreFilterCutoffHz,
      nyquistHz - SignalConstants.nyquistSafetyMarginHz,
    );
    final List<_BiquadSection> sections = _designHighLowSections(
      cutoffNorm: clampedCutoff / nyquistHz,
      isHighPass: true,
    );
    return _applyZeroPhaseFiltfilt(signal, sections);
  }

  /// Applies a zero-phase 4th-order Butterworth low-pass filter at [cutoffHz].
  static Float64List lowpassFiltfilt({
    required Float64List signal,
    required int sampleRateHz,
    required double cutoffHz,
  }) {
    if (signal.length < SignalConstants.minAnalysisSamples || cutoffHz <= 0.0) {
      return Float64List.fromList(signal);
    }

    final double nyquistHz = sampleRateHz / MathConstants.doubleTwo;
    final double clampedCutoff = cutoffHz.clamp(
      SignalConstants.minPreFilterCutoffHz,
      nyquistHz - SignalConstants.nyquistSafetyMarginHz,
    );
    final List<_BiquadSection> sections = _designHighLowSections(
      cutoffNorm: clampedCutoff / nyquistHz,
      isHighPass: false,
    );
    return _applyZeroPhaseFiltfilt(signal, sections);
  }

  /// Applies optional manual high-pass and/or low-pass zero-phase pre-filters.
  static Float64List applyPreFilter({
    required Float64List signal,
    required int sampleRateHz,
    double? highPassCutoffHz,
    double? lowPassCutoffHz,
  }) {
    final bool hasHp = highPassCutoffHz != null && highPassCutoffHz > 0.0;
    final bool hasLp = lowPassCutoffHz != null && lowPassCutoffHz > 0.0;
    if (!hasHp && !hasLp) {
      return signal;
    }

    Float64List result = signal;
    if (hasHp) {
      result = highpassFiltfilt(
        signal: result,
        sampleRateHz: sampleRateHz,
        cutoffHz: highPassCutoffHz,
      );
    }
    if (hasLp && (!hasHp || lowPassCutoffHz > highPassCutoffHz)) {
      result = lowpassFiltfilt(
        signal: result,
        sampleRateHz: sampleRateHz,
        cutoffHz: lowPassCutoffHz,
      );
    }
    return result;
  }

  static Float64List _applyZeroPhaseFiltfilt(
    Float64List signal,
    List<_BiquadSection> sections,
  ) {
    final int maxPad = signal.length - MathConstants.intOne;
    final int desiredPad = SignalConstants.filtfiltPadMultiplier *
        sections.length *
        MathConstants.intThree;
    final int padLen = math.min(maxPad, desiredPad);

    final Float64List padded = _reflectPad(signal, padLen);
    final Float64List forward = _applySosCascade(padded, sections);
    final Float64List reversedForward = _reverse(forward);
    final Float64List backward = _applySosCascade(reversedForward, sections);
    final Float64List zeroPhase = _reverse(backward);

    final Float64List result = Float64List(signal.length);
    for (int i = 0; i < signal.length; i++) {
      result[i] = zeroPhase[padLen + i];
    }
    return result;
  }

  static List<_BiquadSection> _designHighLowSections({
    required double cutoffNorm,
    required bool isHighPass,
  }) {
    final double w =
        MathConstants.doubleTwo * math.tan(MathConstants.halfPi * cutoffNorm);
    final List<_BiquadSection> sections = <_BiquadSection>[];
    const int order = SignalConstants.butterworthOrder;
    const int halfOrder = SignalConstants.biquadSectionCount;
    const _Complex two = _Complex(MathConstants.doubleTwo, 0.0);

    for (int k = 0; k < halfOrder; k++) {
      final double angle = math.pi *
          (SignalConstants.butterworthAngleStepMultiplier * k +
              SignalConstants.butterworthAngleOffset +
              order) /
          (SignalConstants.butterworthAngleStepMultiplier * order);
      final _Complex protoPole = _Complex(math.cos(angle), math.sin(angle));
      final _Complex analogPole =
          isHighPass ? (_Complex(w, 0.0) / protoPole) : protoPole.scale(w);

      final _Complex zPole = (two + analogPole) / (two - analogPole);
      final double a1 = -MathConstants.doubleTwo * zPole.re;
      final double a2 = zPole.absSquared;

      if (isHighPass) {
        final double gain = (MathConstants.doubleOne - a1 + a2) /
            SignalConstants.butterworthHighLowGainDivisor;
        sections.add(
          _BiquadSection(
            b0: gain,
            b1: -MathConstants.doubleTwo * gain,
            b2: gain,
            a1: a1,
            a2: a2,
          ),
        );
      } else {
        final double gain = (MathConstants.doubleOne + a1 + a2) /
            SignalConstants.butterworthHighLowGainDivisor;
        sections.add(
          _BiquadSection(
            b0: gain,
            b1: MathConstants.doubleTwo * gain,
            b2: gain,
            a1: a1,
            a2: a2,
          ),
        );
      }
    }

    return sections;
  }

  /// Designs 4 cascaded digital biquad sections for a 4th-order Butterworth
  /// bandpass filter using bilinear transformation of analog poles.
  static List<_BiquadSection> _designBandpassSections({
    required double lowNorm,
    required double highNorm,
  }) {
    final double w1 =
        MathConstants.doubleTwo * math.tan(MathConstants.halfPi * lowNorm);
    final double w2 =
        MathConstants.doubleTwo * math.tan(MathConstants.halfPi * highNorm);
    final double bandwidth = w2 - w1;
    final double w0Squared = w1 * w2;
    final double centerOmega =
        MathConstants.doubleTwo * math.atan(math.sqrt(w0Squared) / MathConstants.doubleTwo);

    final List<_BiquadSection> sections = <_BiquadSection>[];
    const int order = SignalConstants.butterworthOrder;
    const int halfOrder = SignalConstants.biquadSectionCount;

    for (int k = 0; k < halfOrder; k++) {
      final double angle = math.pi *
          (SignalConstants.butterworthAngleStepMultiplier * k +
              SignalConstants.butterworthAngleOffset +
              order) /
          (SignalConstants.butterworthAngleStepMultiplier * order);
      final _Complex protoPole = _Complex(math.cos(angle), math.sin(angle));

      final _Complex scaledP = protoPole.scale(bandwidth);
      final _Complex discriminant = (scaledP * scaledP) -
          _Complex(MathConstants.doubleFour * w0Squared, 0.0);
      final _Complex rootDisc = discriminant.sqrt();

      final _Complex analogPolePlus =
          (scaledP + rootDisc).scale(MathConstants.doubleHalf);
      final _Complex analogPoleMinus =
          (scaledP - rootDisc).scale(MathConstants.doubleHalf);

      sections.add(_analogPoleToDigitalBandpassBiquad(analogPolePlus, centerOmega));
      sections.add(_analogPoleToDigitalBandpassBiquad(analogPoleMinus, centerOmega));
    }

    return sections;
  }

  static _BiquadSection _analogPoleToDigitalBandpassBiquad(
    _Complex analogPole,
    double centerOmega,
  ) {
    const _Complex two = _Complex(MathConstants.doubleTwo, 0.0);
    final _Complex zPole = (two + analogPole) / (two - analogPole);
    final double a1 = -MathConstants.doubleTwo * zPole.re;
    final double a2 = zPole.absSquared;

    // Bandpass biquad has digital zeros at z = +1 and z = -1 -> (1 - z^-2).
    final double cosW = math.cos(centerOmega);
    final double sinW = math.sin(centerOmega);
    final double cos2W = math.cos(MathConstants.doubleTwo * centerOmega);
    final double sin2W = math.sin(MathConstants.doubleTwo * centerOmega);

    final _Complex numAtCenter = _Complex(
      MathConstants.doubleOne - cos2W,
      sin2W,
    );
    final _Complex denAtCenter = _Complex(
      MathConstants.doubleOne + a1 * cosW + a2 * cos2W,
      -a1 * sinW - a2 * sin2W,
    );

    final double rawGain = numAtCenter.abs / (denAtCenter.abs + MathConstants.normEpsilon);
    final double gain = MathConstants.doubleOne / (rawGain + MathConstants.normEpsilon);

    return _BiquadSection(
      b0: gain,
      b1: 0.0,
      b2: -gain,
      a1: a1,
      a2: a2,
    );
  }

  static Float64List _applySosCascade(
    Float64List input,
    List<_BiquadSection> sections,
  ) {
    Float64List current = input;
    for (final _BiquadSection section in sections) {
      final Float64List output = Float64List(current.length);
      double z1 = 0.0;
      double z2 = 0.0;
      for (int i = 0; i < current.length; i++) {
        final double x = current[i];
        final double y = section.b0 * x + z1;
        z1 = section.b1 * x - section.a1 * y + z2;
        z2 = section.b2 * x - section.a2 * y;
        output[i] = y;
      }
      current = output;
    }
    return current;
  }

  static Float64List _reflectPad(Float64List signal, int padLen) {
    final int n = signal.length;
    final Float64List padded = Float64List(n + MathConstants.intTwo * padLen);
    final double firstVal = signal[0];
    final double lastVal = signal[n - MathConstants.intOne];

    for (int i = 0; i < padLen; i++) {
      padded[i] = MathConstants.doubleTwo * firstVal - signal[padLen - i];
    }
    for (int i = 0; i < n; i++) {
      padded[padLen + i] = signal[i];
    }
    for (int i = 0; i < padLen; i++) {
      final int mirrorIdx = n - MathConstants.intTwo - i;
      padded[padLen + n + i] = MathConstants.doubleTwo * lastVal - signal[mirrorIdx];
    }
    return padded;
  }

  static Float64List _reverse(Float64List input) {
    final int n = input.length;
    final Float64List reversed = Float64List(n);
    for (int i = 0; i < n; i++) {
      reversed[i] = input[n - MathConstants.intOne - i];
    }
    return reversed;
  }
}

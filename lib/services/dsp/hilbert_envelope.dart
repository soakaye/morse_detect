import 'dart:math' as math;
import 'dart:typed_data';

import '../../constants/math_constants.dart';
import 'fft_engine.dart';

/// Computes the analytic signal envelope via FFT Hilbert transform and
/// centered moving-average smoothing.
abstract final class HilbertEnvelope {
  /// Computes the instantaneous amplitude envelope of [signal] using the
  /// exact frequency-domain Hilbert transform.
  static Float64List computeEnvelope(Float64List signal) {
    if (signal.isEmpty) {
      return Float64List(0);
    }

    final int n = signal.length;
    final int fftSize = FftEngine.nextPowerOfTwo(n);
    final Float64List real = Float64List(fftSize);
    final Float64List imag = Float64List(fftSize);

    for (int i = 0; i < n; i++) {
      real[i] = signal[i];
    }

    FftEngine.transformInPlace(real, imag);

    final int halfSize = fftSize ~/ MathConstants.intTwo;
    for (int bin = MathConstants.intOne; bin < halfSize; bin++) {
      real[bin] *= MathConstants.doubleTwo;
      imag[bin] *= MathConstants.doubleTwo;
    }
    for (int bin = halfSize + MathConstants.intOne; bin < fftSize; bin++) {
      real[bin] = 0.0;
      imag[bin] = 0.0;
    }

    FftEngine.transformInPlace(real, imag, inverse: true);

    final Float64List envelope = Float64List(n);
    for (int i = 0; i < n; i++) {
      final double re = real[i];
      final double im = imag[i];
      envelope[i] = math.sqrt(re * re + im * im);
    }
    return envelope;
  }

  /// Applies a centered moving-average filter of width [windowSamples]
  /// matching zero-padded `mode='same'` convolution in O(N) time.
  static Float64List smoothMovingAverage(
    Float64List signal,
    int windowSamples,
  ) {
    final int n = signal.length;
    if (n == 0 || windowSamples <= MathConstants.intOne) {
      return Float64List.fromList(signal);
    }

    final Float64List prefix = Float64List(n + MathConstants.intOne);
    for (int i = 0; i < n; i++) {
      prefix[i + MathConstants.intOne] = prefix[i] + signal[i];
    }

    final int halfLeft = windowSamples ~/ MathConstants.intTwo;
    final int halfRight = windowSamples - MathConstants.intOne - halfLeft;
    final double invWindow = MathConstants.doubleOne / windowSamples;
    final Float64List smoothed = Float64List(n);

    for (int i = 0; i < n; i++) {
      final int startIdx = math.max(0, i - halfLeft);
      final int endIdx = math.min(n - MathConstants.intOne, i + halfRight);
      smoothed[i] =
          (prefix[endIdx + MathConstants.intOne] - prefix[startIdx]) * invWindow;
    }
    return smoothed;
  }
}

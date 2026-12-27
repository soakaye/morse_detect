import 'dart:math' as math;
import 'dart:typed_data';

import '../../constants/math_constants.dart';
import '../../constants/signal_constants.dart';

/// Pure-Dart radix-2 Cooley-Tukey FFT and spectral utility functions.
abstract final class FftEngine {
  /// Returns the smallest power of two greater than or equal to [length].
  static int nextPowerOfTwo(int length) {
    int size = SignalConstants.minPowerOfTwo;
    while (size < length) {
      size <<= MathConstants.intOne;
    }
    return size;
  }

  /// Generates a periodic Hann window of length [size].
  static Float64List hannWindow(int size) {
    final Float64List window = Float64List(size);
    if (size <= MathConstants.intOne) {
      if (size == MathConstants.intOne) {
        window[0] = MathConstants.doubleOne;
      }
      return window;
    }
    final double denominator = (size - MathConstants.intOne).toDouble();
    for (int index = 0; index < size; index++) {
      final double phase = MathConstants.twoPi * index / denominator;
      window[index] =
          MathConstants.doubleHalf * (MathConstants.doubleOne - math.cos(phase));
    }
    return window;
  }

  /// Performs an in-place radix-2 FFT (or inverse FFT when [inverse] is true).
  ///
  /// Both [real] and [imag] must share the same power-of-two length.
  static void transformInPlace(
    Float64List real,
    Float64List imag, {
    bool inverse = false,
  }) {
    final int n = real.length;
    if (n <= MathConstants.intOne) {
      return;
    }

    int bitReversed = 0;
    for (int i = MathConstants.intOne; i < n; i++) {
      int bit = n >> MathConstants.intOne;
      while ((bitReversed & bit) != 0) {
        bitReversed ^= bit;
        bit >>= MathConstants.intOne;
      }
      bitReversed ^= bit;
      if (i < bitReversed) {
        final double tempRe = real[i];
        real[i] = real[bitReversed];
        real[bitReversed] = tempRe;

        final double tempIm = imag[i];
        imag[i] = imag[bitReversed];
        imag[bitReversed] = tempIm;
      }
    }

    final double directionSign =
        inverse ? MathConstants.doubleOne : MathConstants.doubleMinusOne;

    for (int len = MathConstants.intTwo; len <= n; len <<= MathConstants.intOne) {
      final double angle = directionSign * MathConstants.twoPi / len;
      final double wLenRe = math.cos(angle);
      final double wLenIm = math.sin(angle);
      final int halfLen = len >> MathConstants.intOne;

      for (int i = 0; i < n; i += len) {
        double wRe = MathConstants.doubleOne;
        double wIm = 0.0;
        for (int j = 0; j < halfLen; j++) {
          final int evenIdx = i + j;
          final int oddIdx = evenIdx + halfLen;
          final double oddRe = real[oddIdx] * wRe - imag[oddIdx] * wIm;
          final double oddIm = real[oddIdx] * wIm + imag[oddIdx] * wRe;

          real[oddIdx] = real[evenIdx] - oddRe;
          imag[oddIdx] = imag[evenIdx] - oddIm;
          real[evenIdx] += oddRe;
          imag[evenIdx] += oddIm;

          final double nextWRe = wRe * wLenRe - wIm * wLenIm;
          wIm = wRe * wLenIm + wIm * wLenRe;
          wRe = nextWRe;
        }
      }
    }

    if (inverse) {
      final double invN = MathConstants.doubleOne / n;
      for (int i = 0; i < n; i++) {
        real[i] *= invN;
        imag[i] *= invN;
      }
    }
  }

  /// Computes single-sided real FFT magnitudes for [signal] zero-padded to [fftSize].
  static Float64List realMagnitudeSpectrum(Float64List signal, int fftSize) {
    final Float64List real = Float64List(fftSize);
    final Float64List imag = Float64List(fftSize);
    final int copyLength = math.min(signal.length, fftSize);
    for (int index = 0; index < copyLength; index++) {
      real[index] = signal[index];
    }

    transformInPlace(real, imag);

    final int binCount = (fftSize ~/ MathConstants.intTwo) + MathConstants.intOne;
    final Float64List magnitudes = Float64List(binCount);
    for (int bin = 0; bin < binCount; bin++) {
      final double re = real[bin];
      final double im = imag[bin];
      magnitudes[bin] = math.sqrt(re * re + im * im);
    }
    return magnitudes;
  }
}

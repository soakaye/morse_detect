import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fftea/fftea.dart';

import '../../constants/math_constants.dart';
import '../../constants/signal_constants.dart';

/// FFT and spectral utility functions backed by SIMD-optimized `package:fftea`.
abstract final class FftEngine {
  /// Returns the smallest power of two greater than or equal to [length].
  static int nextPowerOfTwo(int length) {
    int size = SignalConstants.minPowerOfTwo;
    while (size < length) {
      size <<= 1;
    }
    return size;
  }

  /// Generates a symmetric Hann window of length [size].
  static Float64List hannWindow(int size) {
    final Float64List window = Float64List(size);
    if (size <= 1) {
      if (size == 1) {
        window[0] = 1.0;
      }
      return window;
    }
    final double denominator = (size - 1).toDouble();
    for (int index = 0; index < size; index++) {
      final double phase = MathConstants.twoPi * index / denominator;
      window[index] = 0.5 * (1.0 - math.cos(phase));
    }
    return window;
  }

  /// Performs an in-place FFT (or inverse FFT when [inverse] is true).
  ///
  /// Both [real] and [imag] must share the same power-of-two length.
  static void transformInPlace(
    Float64List real,
    Float64List imag, {
    bool inverse = false,
  }) {
    final int n = real.length;
    if (n <= 1) {
      return;
    }

    final Float64x2List complex = Float64x2List(n);
    for (int i = 0; i < n; i++) {
      complex[i] = Float64x2(real[i], imag[i]);
    }

    final FFT fft = FFT(n);
    if (inverse) {
      fft.inPlaceInverseFft(complex);
    } else {
      fft.inPlaceFft(complex);
    }

    for (int i = 0; i < n; i++) {
      final Float64x2 value = complex[i];
      real[i] = value.x;
      imag[i] = value.y;
    }
  }

  /// Computes single-sided real FFT magnitudes for [signal] zero-padded to [fftSize].
  static Float64List realMagnitudeSpectrum(Float64List signal, int fftSize) {
    final Float64List real = Float64List(fftSize);
    final Float64List imag = Float64List(fftSize);
    final int copyLength = math.min(signal.length, fftSize);
    real.setRange(0, copyLength, signal);

    transformInPlace(real, imag);

    final int binCount = (fftSize ~/ 2) + 1;
    final Float64List magnitudes = Float64List(binCount);
    for (int bin = 0; bin < binCount; bin++) {
      final double re = real[bin];
      final double im = imag[bin];
      magnitudes[bin] = math.sqrt(re * re + im * im);
    }
    return magnitudes;
  }
}

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:morse_detect/constants/math_constants.dart';
import 'package:morse_detect/services/dsp/fft_engine.dart';
import 'package:morse_detect/services/dsp/hilbert_envelope.dart';

import '../test_constants.dart';

void main() {
  group('FftEngine and HilbertEnvelope', () {
    test('detects peak bin of pure sine wave within tolerance', () {
      final Float64List signal = Float64List(TestConstants.fftTestLength);
      for (int i = 0; i < signal.length; i++) {
        final double t = i / TestConstants.sampleRate;
        signal[i] = math.sin(MathConstants.twoPi * TestConstants.carrierHz * t);
      }

      final int fftSize = FftEngine.nextPowerOfTwo(signal.length);
      final Float64List mags = FftEngine.realMagnitudeSpectrum(signal, fftSize);

      int bestBin = 0;
      double bestMag = 0.0;
      for (int bin = 0; bin < mags.length; bin++) {
        if (mags[bin] > bestMag) {
          bestMag = mags[bin];
          bestBin = bin;
        }
      }
      final double detectedHz = bestBin * TestConstants.sampleRate / fftSize;
      expect(
        (detectedHz - TestConstants.carrierHz).abs(),
        lessThan(TestConstants.carrierToleranceHz),
      );
    });

    test('round-trips forward and inverse FFT accurately', () {
      final Float64List original = Float64List(TestConstants.fftTestLength);
      final Float64List real = Float64List(TestConstants.fftTestLength);
      final Float64List imag = Float64List(TestConstants.fftTestLength);

      for (int i = 0; i < original.length; i++) {
        final double t = i / TestConstants.sampleRate;
        final double val =
            math.sin(MathConstants.twoPi * TestConstants.carrierHz * t) +
                MathConstants.doubleHalf *
                    math.cos(
                      MathConstants.twoPi * TestConstants.altCarrierHz * t,
                    );
        original[i] = val;
        real[i] = val;
      }

      FftEngine.transformInPlace(real, imag);
      FftEngine.transformInPlace(real, imag, inverse: true);

      for (int i = 0; i < original.length; i++) {
        expect(
          (real[i] - original[i]).abs(),
          lessThan(TestConstants.strictTolerance),
        );
      }
    });

    test('computes flat analytic Hilbert envelope for steady sine tone', () {
      final Float64List signal = Float64List(TestConstants.fftTestLength);
      for (int i = 0; i < signal.length; i++) {
        final double t = i / TestConstants.sampleRate;
        signal[i] = TestConstants.toneAmplitude *
            math.sin(MathConstants.twoPi * TestConstants.carrierHz * t);
      }

      final Float64List envelope = HilbertEnvelope.computeEnvelope(signal);
      const int startIdx = TestConstants.envelopeTrimSamples;
      final int endIdx = signal.length - TestConstants.envelopeTrimSamples;

      for (int i = startIdx; i < endIdx; i++) {
        expect(
          (envelope[i] - TestConstants.toneAmplitude).abs(),
          lessThan(TestConstants.envelopeFlatnessTolerance),
        );
      }
    });
  });
}

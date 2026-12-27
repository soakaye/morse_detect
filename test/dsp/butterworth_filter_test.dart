import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:morse_detect/constants/math_constants.dart';
import 'package:morse_detect/constants/signal_constants.dart';
import 'package:morse_detect/services/dsp/butterworth_filter.dart';

import '../test_constants.dart';

double _rmsSlice(Float64List data, int start, int end) {
  double sumSq = 0.0;
  for (int i = start; i < end; i++) {
    sumSq += data[i] * data[i];
  }
  return math.sqrt(sumSq / (end - start));
}

void main() {
  group('ButterworthFilter', () {
    test('preserves passband carrier tone and attenuates out-of-band tone', () {
      final Float64List passTone = Float64List(TestConstants.fftTestLength);
      final Float64List stopTone = Float64List(TestConstants.fftTestLength);

      for (int i = 0; i < TestConstants.fftTestLength; i++) {
        final double t = i / TestConstants.sampleRate;
        passTone[i] =
            math.sin(MathConstants.twoPi * TestConstants.carrierHz * t);
        stopTone[i] =
            math.sin(MathConstants.twoPi * TestConstants.stopbandHz * t);
      }

      final Float64List filteredPass = ButterworthFilter.bandpassFiltfilt(
        signal: passTone,
        sampleRateHz: TestConstants.sampleRate,
        lowCutHz:
            TestConstants.carrierHz - SignalConstants.narrowBandpassHalfWidthHz,
        highCutHz:
            TestConstants.carrierHz + SignalConstants.narrowBandpassHalfWidthHz,
      );
      final Float64List filteredStop = ButterworthFilter.bandpassFiltfilt(
        signal: stopTone,
        sampleRateHz: TestConstants.sampleRate,
        lowCutHz:
            TestConstants.carrierHz - SignalConstants.narrowBandpassHalfWidthHz,
        highCutHz:
            TestConstants.carrierHz + SignalConstants.narrowBandpassHalfWidthHz,
      );

      const int trim = TestConstants.envelopeTrimSamples;
      const int end = TestConstants.fftTestLength - trim;
      final double passGain =
          _rmsSlice(filteredPass, trim, end) / _rmsSlice(passTone, trim, end);
      final double stopGain =
          _rmsSlice(filteredStop, trim, end) / _rmsSlice(stopTone, trim, end);

      expect(passGain, greaterThan(TestConstants.passbandMinGain));
      expect(stopGain, lessThan(TestConstants.stopbandAttenuationRatio));
    });

    test('highpass, lowpass, and applyPreFilter isolate target frequency band',
        () {
      const int n = TestConstants.fftTestLength;
      const int sr = TestConstants.sampleRate;
      final Float64List lowTone = Float64List(n);
      final Float64List midTone = Float64List(n);
      final Float64List highTone = Float64List(n);
      for (int i = 0; i < n; i++) {
        final double t = i / sr;
        lowTone[i] = math.sin(MathConstants.twoPi * 200.0 * t);
        midTone[i] = math.sin(MathConstants.twoPi * 1000.0 * t);
        highTone[i] = math.sin(MathConstants.twoPi * 3000.0 * t);
      }

      const int trim = TestConstants.envelopeTrimSamples;
      const int end = n - trim;

      final Float64List hpLow = ButterworthFilter.highpassFiltfilt(
        signal: lowTone,
        sampleRateHz: sr,
        cutoffHz: 600.0,
      );
      final Float64List hpMid = ButterworthFilter.highpassFiltfilt(
        signal: midTone,
        sampleRateHz: sr,
        cutoffHz: 600.0,
      );
      expect(
        _rmsSlice(hpLow, trim, end) / _rmsSlice(lowTone, trim, end),
        lessThan(TestConstants.stopbandAttenuationRatio),
      );
      expect(
        _rmsSlice(hpMid, trim, end) / _rmsSlice(midTone, trim, end),
        greaterThan(TestConstants.passbandMinGain),
      );

      final Float64List lpHigh = ButterworthFilter.lowpassFiltfilt(
        signal: highTone,
        sampleRateHz: sr,
        cutoffHz: 1500.0,
      );
      final Float64List lpMid = ButterworthFilter.lowpassFiltfilt(
        signal: midTone,
        sampleRateHz: sr,
        cutoffHz: 1500.0,
      );
      expect(
        _rmsSlice(lpHigh, trim, end) / _rmsSlice(highTone, trim, end),
        lessThan(TestConstants.stopbandAttenuationRatio),
      );
      expect(
        _rmsSlice(lpMid, trim, end) / _rmsSlice(midTone, trim, end),
        greaterThan(TestConstants.passbandMinGain),
      );

      final Float64List preFiltered = ButterworthFilter.applyPreFilter(
        signal: midTone,
        sampleRateHz: sr,
        highPassCutoffHz: 600.0,
        lowPassCutoffHz: 1500.0,
      );
      expect(
        _rmsSlice(preFiltered, trim, end) / _rmsSlice(midTone, trim, end),
        greaterThan(TestConstants.passbandMinGain),
      );
    });
  });
}

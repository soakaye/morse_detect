import 'dart:math' as math;
import 'dart:typed_data';

import '../../constants/math_constants.dart';
import '../../constants/signal_constants.dart';
import 'fft_engine.dart';

/// Decimated STFT spectrogram representation ready for heatmap rendering.
class SpectrogramGrid {
  /// Creates a [SpectrogramGrid].
  const SpectrogramGrid({
    required this.timesSec,
    required this.freqsHz,
    required this.dbMatrix,
    required this.displayMaxHz,
  });

  /// Time bin centers in seconds on the track timeline.
  final Float64List timesSec;

  /// Frequency bin centers in Hertz.
  final Float64List freqsHz;

  /// Row-major dB matrix of length `freqsHz.length * timesSec.length`.
  final Float64List dbMatrix;

  /// Upper frequency display bound in Hertz.
  final double displayMaxHz;
}

/// Computes Short-Time Fourier Transform (STFT) power spectrograms in dB.
abstract final class SpectrogramBuilder {
  /// Builds a decimated STFT spectrogram for [segment] matching the parameters
  /// in `extract_morse.py` (`nperseg=512`, `noverlap=480`).
  static SpectrogramGrid compute({
    required Float64List segment,
    required int sampleRateHz,
    required double startOffsetSec,
    required double carrierFreqHz,
  }) {
    final double nyquistHz = sampleRateHz / MathConstants.doubleTwo;
    final double preferredMaxHz =
        carrierFreqHz > SignalConstants.spectrogramHighCarrierTriggerHz
            ? carrierFreqHz + SignalConstants.spectrogramCarrierHeadroomHz
            : SignalConstants.spectrogramDefaultMaxHz;
    final double displayMaxHz = math.min(nyquistHz, preferredMaxHz);

    final int nPerSeg = math.min(
      SignalConstants.spectrogramWindowSize,
      FftEngine.nextPowerOfTwo(
        math.max(SignalConstants.minPowerOfTwo, segment.length),
      ),
    );
    if (segment.length < nPerSeg || nPerSeg < SignalConstants.minPowerOfTwo) {
      return SpectrogramGrid(
        timesSec: Float64List(0),
        freqsHz: Float64List(0),
        dbMatrix: Float64List(0),
        displayMaxHz: displayMaxHz,
      );
    }

    final int hop = math.max(
      MathConstants.intOne,
      SignalConstants.spectrogramWindowSize - SignalConstants.spectrogramOverlap,
    );
    final int rawFrameCount =
        ((segment.length - nPerSeg) ~/ hop) + MathConstants.intOne;
    final int timeStep = math.max(
      MathConstants.intOne,
      (rawFrameCount / SignalConstants.maxSpectrogramTimeBins).ceil(),
    );
    final int outTimeCount =
        ((rawFrameCount - MathConstants.intOne) ~/ timeStep) +
            MathConstants.intOne;

    final int fullFreqBins = (nPerSeg ~/ MathConstants.intTwo) + MathConstants.intOne;
    final double freqResolution = sampleRateHz / nPerSeg;
    final int maxVisibleBin = math.min(
      fullFreqBins - MathConstants.intOne,
      (displayMaxHz / freqResolution).ceil(),
    );
    final int visibleFreqCount = maxVisibleBin + MathConstants.intOne;
    final int freqStep = math.max(
      MathConstants.intOne,
      (visibleFreqCount / SignalConstants.maxSpectrogramFreqBins).ceil(),
    );
    final int outFreqCount =
        ((visibleFreqCount - MathConstants.intOne) ~/ freqStep) +
            MathConstants.intOne;

    final Float64List window = FftEngine.hannWindow(nPerSeg);
    double windowPowerSum = 0.0;
    for (int i = 0; i < nPerSeg; i++) {
      windowPowerSum += window[i] * window[i];
    }
    final double psdScale =
        MathConstants.doubleOne / (sampleRateHz * windowPowerSum + MathConstants.logEpsilon);

    final Float64List timesSec = Float64List(outTimeCount);
    final Float64List freqsHz = Float64List(outFreqCount);
    final Float64List dbMatrix = Float64List(outFreqCount * outTimeCount);

    for (int fIdx = 0; fIdx < outFreqCount; fIdx++) {
      freqsHz[fIdx] = (fIdx * freqStep) * freqResolution;
    }

    final Float64List real = Float64List(nPerSeg);
    final Float64List imag = Float64List(nPerSeg);

    for (int outT = 0; outT < outTimeCount; outT++) {
      final int frameIndex = outT * timeStep;
      final int sampleStart = frameIndex * hop;
      final double centerSample =
          sampleStart + (nPerSeg * MathConstants.doubleHalf);
      timesSec[outT] = startOffsetSec + centerSample / sampleRateHz;

      for (int i = 0; i < nPerSeg; i++) {
        real[i] = segment[sampleStart + i] * window[i];
        imag[i] = 0.0;
      }
      FftEngine.transformInPlace(real, imag);

      for (int outF = 0; outF < outFreqCount; outF++) {
        final int bin = outF * freqStep;
        final double re = real[bin];
        final double im = imag[bin];
        final double magSq = re * re + im * im;
        final double oneSidedFactor =
            (bin == 0 || bin == nPerSeg ~/ MathConstants.intTwo)
                ? MathConstants.doubleOne
                : MathConstants.doubleTwo;
        final double psd = magSq * psdScale * oneSidedFactor;
        final double db = MathConstants.logBase10Scale *
            (math.log(psd + MathConstants.logEpsilon) / math.ln10);
        dbMatrix[outF * outTimeCount + outT] = db;
      }
    }

    return SpectrogramGrid(
      timesSec: timesSec,
      freqsHz: freqsHz,
      dbMatrix: dbMatrix,
      displayMaxHz: displayMaxHz,
    );
  }
}

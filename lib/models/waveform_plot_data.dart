import 'dart:typed_data';

/// Decimated time-series and spectrogram data prepared for interactive charts.
class WaveformPlotData {
  /// Creates a [WaveformPlotData] payload for synchronized canvas rendering.
  const WaveformPlotData({
    required this.windowStartSec,
    required this.windowEndSec,
    required this.signalStartSec,
    required this.signalEndSec,
    required this.waveformTimesSec,
    required this.waveformMinValues,
    required this.waveformMaxValues,
    required this.envelopeTimesSec,
    required this.envelopeValues,
    required this.envelopeThreshold,
    required this.envelopePeak,
    required this.spectrogramTimesSec,
    required this.spectrogramFreqsHz,
    required this.spectrogramDbMatrix,
    required this.spectrogramDisplayMaxHz,
  });

  /// Start timestamp of the displayed surrounding waveform window in seconds.
  final double windowStartSec;

  /// End timestamp of the displayed surrounding waveform window in seconds.
  final double windowEndSec;

  /// Start timestamp of the detected Morse signal region in seconds.
  final double signalStartSec;

  /// End timestamp of the detected Morse signal region in seconds.
  final double signalEndSec;

  /// Timestamps for min/max decimated raw surrounding waveform buckets.
  final Float64List waveformTimesSec;

  /// Minimum amplitude per bucket for the raw surrounding waveform.
  final Float64List waveformMinValues;

  /// Maximum amplitude per bucket for the raw surrounding waveform.
  final Float64List waveformMaxValues;

  /// Timestamps for the decimated bandpass envelope curve.
  final Float64List envelopeTimesSec;

  /// Smoothed Hilbert bandpass envelope amplitudes.
  final Float64List envelopeValues;

  /// Detection threshold applied to the bandpass envelope.
  final double envelopeThreshold;

  /// Peak value of the smoothed bandpass envelope.
  final double envelopePeak;

  /// Spectrogram time bin centers in seconds.
  final Float64List spectrogramTimesSec;

  /// Spectrogram frequency bin centers in Hertz.
  final Float64List spectrogramFreqsHz;

  /// Flattened spectrogram magnitude matrix in dB (row-major: freq * timeCount + t).
  final Float64List spectrogramDbMatrix;

  /// Upper frequency display limit in Hertz for the spectrogram axis.
  final double spectrogramDisplayMaxHz;

  /// Total duration spanned by the surrounding display window in seconds.
  double get windowDurationSec => windowEndSec - windowStartSec;
}

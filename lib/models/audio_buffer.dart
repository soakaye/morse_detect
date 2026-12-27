import 'dart:typed_data';

/// Immutable mono audio buffer holding normalized samples in [-1.0, 1.0].
class AudioBuffer {
  /// Creates an [AudioBuffer] from normalized mono PCM [samples].
  const AudioBuffer({
    required this.samples,
    required this.sampleRateHz,
    required this.sourceLabel,
    this.baseOffsetSeconds = 0.0,
  });

  /// Normalized mono samples in the range [-1.0, 1.0].
  final Float64List samples;

  /// Audio sample rate in Hertz.
  final int sampleRateHz;

  /// Human-readable source label (file name or URL).
  final String sourceLabel;

  /// Track start offset in seconds when clipped from a longer recording.
  final double baseOffsetSeconds;

  /// Total duration of this buffer in seconds.
  double get durationSeconds {
    if (sampleRateHz <= 0) {
      return 0.0;
    }
    return samples.length / sampleRateHz;
  }
}

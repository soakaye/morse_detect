import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:record/record.dart';

import '../../constants/audio_constants.dart';
import '../../constants/math_constants.dart';
import '../../constants/transmit_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/audio_buffer.dart';

/// Pure-Dart accumulator and silence-timeout detector for hybrid mic RX.
///
/// Tracks incoming PCM16 audio chunks, computes live RMS levels, detects when
/// a Morse tone onset occurs, and signals auto-commit after a configurable
/// trailing silence window (or when [maxDurationSec] is reached).
class SilenceAutoCommitDetector {
  /// Creates a [SilenceAutoCommitDetector].
  SilenceAutoCommitDetector({
    this.sampleRateHz = TransmitConstants.micSampleRateHz,
    this.silenceTimeoutSec = TransmitConstants.defaultSilenceCommitSec,
    this.onsetRmsThreshold = TransmitConstants.micOnsetRmsThreshold,
    this.silenceRmsThreshold = TransmitConstants.micSilenceRmsThreshold,
    this.maxDurationSec = TransmitConstants.micMaxRecordingSec,
  });

  /// Audio sample rate in Hertz.
  final int sampleRateHz;

  /// Trailing silence duration after signal onset before auto-commit triggers.
  final double silenceTimeoutSec;

  /// RMS threshold that marks valid Morse tone onset.
  final double onsetRmsThreshold;

  /// RMS threshold below which audio is counted as trailing silence.
  final double silenceRmsThreshold;

  /// Hard cap on buffered recording duration in seconds.
  final double maxDurationSec;

  final List<Float64List> _chunks = <Float64List>[];
  int _totalSamples = 0;
  bool _hasDetectedSignal = false;
  double _trailingSilenceSec = 0.0;

  /// Whether at least one chunk above [onsetRmsThreshold] has been seen.
  bool get hasDetectedSignal => _hasDetectedSignal;

  /// Accumulated trailing silence duration in seconds since the last tone.
  double get trailingSilenceSec => _trailingSilenceSec;

  /// Total duration captured so far in seconds.
  double get capturedDurationSec =>
      sampleRateHz > 0 ? _totalSamples / sampleRateHz : 0.0;

  /// Clears all buffered samples and resets detector state.
  void reset() {
    _chunks.clear();
    _totalSamples = 0;
    _hasDetectedSignal = false;
    _trailingSilenceSec = 0.0;
  }

  /// Appends a little-endian signed 16-bit mono PCM byte chunk and evaluates
  /// auto-commit conditions.
  ({double rmsLevel, bool shouldCommit}) feedPcm16Bytes(
    Uint8List pcmBytes, {
    bool autoCommitEnabled = true,
  }) {
    final int sampleCount =
        pcmBytes.length ~/ TransmitConstants.micPcm16BytesPerSample;
    if (sampleCount <= 0) {
      return (rmsLevel: 0.0, shouldCommit: false);
    }

    final ByteData data = ByteData.sublistView(pcmBytes);
    final Float64List normalized = Float64List(sampleCount);
    for (int i = 0; i < sampleCount; i++) {
      final int offset = i * TransmitConstants.micPcm16BytesPerSample;
      final int sample = data.getInt16(offset, Endian.little);
      normalized[i] = sample / AudioConstants.pcm16Scale;
    }

    return feedSamples(normalized, autoCommitEnabled: autoCommitEnabled);
  }

  /// Appends normalized mono floating-point samples and evaluates auto-commit.
  ({double rmsLevel, bool shouldCommit}) feedSamples(
    Float64List chunk, {
    bool autoCommitEnabled = true,
  }) {
    if (chunk.isEmpty) {
      return (rmsLevel: 0.0, shouldCommit: false);
    }

    double sumSq = 0.0;
    for (int i = 0; i < chunk.length; i++) {
      final double val = chunk[i];
      sumSq += val * val;
    }
    _chunks.add(chunk);
    _totalSamples += chunk.length;

    final double rms = math.sqrt(sumSq / chunk.length);
    final double chunkSec = chunk.length / sampleRateHz;

    if (rms >= onsetRmsThreshold) {
      _hasDetectedSignal = true;
      _trailingSilenceSec = 0.0;
    } else if (_hasDetectedSignal && rms < silenceRmsThreshold) {
      _trailingSilenceSec += chunkSec;
    } else if (_hasDetectedSignal && rms >= silenceRmsThreshold) {
      _trailingSilenceSec = 0.0;
    }

    final bool reachedSilence = autoCommitEnabled &&
        _hasDetectedSignal &&
        _trailingSilenceSec >= silenceTimeoutSec;
    final bool reachedMaxDuration = capturedDurationSec >= maxDurationSec;

    return (
      rmsLevel: (rms * TransmitConstants.micLevelBoost).clamp(
        0.0,
        MathConstants.doubleOne,
      ),
      shouldCommit: reachedSilence || reachedMaxDuration,
    );
  }

  /// Exports accumulated samples into an immutable [AudioBuffer].
  AudioBuffer buildBuffer({
    String sourceLabel = UiStrings.sourceBadgeMic,
  }) {
    final Float64List merged = Float64List(_totalSamples);
    int offset = 0;
    for (final Float64List chunk in _chunks) {
      merged.setRange(offset, offset + chunk.length, chunk);
      offset += chunk.length;
    }
    return AudioBuffer(
      samples: merged,
      sampleRateHz: sampleRateHz,
      sourceLabel: sourceLabel,
    );
  }
}

/// Cross-platform microphone recorder interface for hybrid RX capture.
abstract interface class MicRecorderService {
  /// Broadcast stream of normalized live input levels (0.0 to 1.0).
  Stream<double> get levelStream;

  /// Broadcast stream emitting captured buffers when silence auto-commit fires.
  Stream<AudioBuffer> get autoCommitStream;

  /// Whether the microphone is currently capturing audio.
  bool get isRecording;

  /// Starts streaming microphone PCM16 audio into the detector.
  Future<void> startListening({
    required bool autoCommitEnabled,
    required double silenceTimeoutSec,
  });

  /// Stops capture immediately and returns the accumulated [AudioBuffer].
  Future<AudioBuffer> stopAndCollect();

  /// Cancels capture and discards accumulated samples.
  Future<void> cancel();

  /// Releases microphone and stream resources.
  Future<void> dispose();
}

/// Default [MicRecorderService] powered by `package:record`.
class RecordMicRecorderService implements MicRecorderService {
  /// Creates a [RecordMicRecorderService].
  RecordMicRecorderService({AudioRecorder? recorder})
      : _recorder = recorder ?? AudioRecorder();

  final AudioRecorder _recorder;
  final StreamController<double> _levelController =
      StreamController<double>.broadcast();
  final StreamController<AudioBuffer> _autoCommitController =
      StreamController<AudioBuffer>.broadcast();

  StreamSubscription<Uint8List>? _audioSub;
  SilenceAutoCommitDetector? _detector;
  bool _isRecording = false;
  bool _autoCommitInFlight = false;

  @override
  Stream<double> get levelStream => _levelController.stream;

  @override
  Stream<AudioBuffer> get autoCommitStream => _autoCommitController.stream;

  @override
  bool get isRecording => _isRecording;

  @override
  Future<void> startListening({
    required bool autoCommitEnabled,
    required double silenceTimeoutSec,
  }) async {
    if (_isRecording) {
      return;
    }

    final bool permitted = await _recorder.hasPermission();
    if (!permitted) {
      throw const FormatException(UiStrings.errorMicPermissionDenied);
    }

    final SilenceAutoCommitDetector detector = SilenceAutoCommitDetector(
      sampleRateHz: TransmitConstants.micSampleRateHz,
      silenceTimeoutSec: silenceTimeoutSec,
    );
    _detector = detector;
    _autoCommitInFlight = false;

    const RecordConfig config = RecordConfig(
      encoder: AudioEncoder.pcm16bits,
      sampleRate: TransmitConstants.micSampleRateHz,
      numChannels: TransmitConstants.micChannels,
    );

    final Stream<Uint8List> pcmStream = await _recorder.startStream(config);
    _isRecording = true;

    _audioSub = pcmStream.listen((Uint8List chunk) {
      final ({double rmsLevel, bool shouldCommit}) status =
          detector.feedPcm16Bytes(
        chunk,
        autoCommitEnabled: autoCommitEnabled,
      );
      if (!_levelController.isClosed) {
        _levelController.add(status.rmsLevel);
      }
      if (status.shouldCommit && !_autoCommitInFlight) {
        _autoCommitInFlight = true;
        unawaited(_triggerAutoCommit());
      }
    });
  }

  Future<void> _triggerAutoCommit() async {
    final AudioBuffer buffer = await stopAndCollect();
    if (!_autoCommitController.isClosed) {
      _autoCommitController.add(buffer);
    }
  }

  @override
  Future<AudioBuffer> stopAndCollect() async {
    await _audioSub?.cancel();
    _audioSub = null;
    if (_isRecording) {
      try {
        await _recorder.stop();
      } catch (_) {
        // Ignore stop errors if stream already ended on platform.
      }
      _isRecording = false;
    }
    final AudioBuffer buffer =
        _detector?.buildBuffer() ??
            AudioBuffer(
              samples: Float64List(0),
              sampleRateHz: TransmitConstants.micSampleRateHz,
              sourceLabel: UiStrings.sourceBadgeMic,
            );
    _detector?.reset();
    _autoCommitInFlight = false;
    if (!_levelController.isClosed) {
      _levelController.add(0.0);
    }
    return buffer;
  }

  @override
  Future<void> cancel() async {
    await _audioSub?.cancel();
    _audioSub = null;
    if (_isRecording) {
      try {
        await _recorder.cancel();
      } catch (_) {
        // Ignore cancel errors if recorder was already stopped.
      }
      _isRecording = false;
    }
    _detector?.reset();
    _autoCommitInFlight = false;
    if (!_levelController.isClosed) {
      _levelController.add(0.0);
    }
  }

  @override
  Future<void> dispose() async {
    await cancel();
    await _levelController.close();
    await _autoCommitController.close();
    await _recorder.dispose();
  }
}

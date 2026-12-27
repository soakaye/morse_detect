import 'dart:async';
import 'dart:typed_data';

import '../../constants/math_constants.dart';
import '../../constants/transmit_constants.dart';
import '../../models/encoded_morse_sequence.dart';
import 'audio_playback_service.dart';

/// Real-time visual state emitted while a CW transmission is playing.
class TransmitVisualState {
  /// Creates a [TransmitVisualState].
  const TransmitVisualState({
    required this.isTransmitting,
    required this.isLampLit,
    required this.activePulseIndex,
    required this.progress,
    this.pulses = const <TransmitPulse>[],
    this.totalDurationSec = 0.0,
  });

  /// Standby state emitted when no CW transmission is active.
  static const TransmitVisualState idle = TransmitVisualState(
    isTransmitting: false,
    isLampLit: false,
    activePulseIndex: MathConstants.intMinusOne,
    progress: 0.0,
  );

  /// Whether CW transmission is currently active.
  final bool isTransmitting;

  /// Whether the signal lamp should be illuminated right now.
  final bool isLampLit;

  /// Index of the active [TransmitPulse], or -1 during silent intervals.
  final int activePulseIndex;

  /// Normalized progress through the transmission from 0.0 to 1.0.
  final double progress;

  /// Scheduled dot/dash pulse intervals for the active transmission.
  final List<TransmitPulse> pulses;

  /// Total playback duration in seconds for the active transmission.
  final double totalDurationSec;
}

/// Coordinates CW audio playback with a synchronized visual signal lamp timer.
class MorseTransmitter {
  /// Creates a [MorseTransmitter] backed by [playbackService].
  MorseTransmitter({required this.playbackService});

  /// Audio playback backend used to output CW tones.
  final AudioPlaybackService playbackService;
  final StreamController<TransmitVisualState> _stateController =
      StreamController<TransmitVisualState>.broadcast();

  Timer? _lampTimer;
  StreamSubscription<PlaybackSnapshot>? _playbackSub;
  Stopwatch? _stopwatch;
  List<TransmitPulse>? _activePulses;
  double _activeTotalDurationSec = 0.0;
  bool _hasAudioClock = false;
  int _sessionId = 0;
  TransmitVisualState _currentState = TransmitVisualState.idle;

  /// Broadcast stream of lamp/progress updates during transmission.
  Stream<TransmitVisualState> get stream => _stateController.stream;

  /// Latest emitted visual state.
  TransmitVisualState get currentState => _currentState;

  /// Starts playing [sequence] and driving the synchronized visual lamp.
  Future<void> transmit(EncodedMorseSequence sequence) async {
    await transmitAudio(
      wavBytes: sequence.wavBytes,
      pulses: sequence.pulses,
      totalDurationSec: sequence.totalDurationSec,
    );
  }

  /// Plays raw [wavBytes] while driving the visual signal lamp from [pulses].
  Future<void> transmitAudio({
    required Uint8List wavBytes,
    required List<TransmitPulse> pulses,
    required double totalDurationSec,
  }) async {
    await stop();
    if (pulses.isEmpty || totalDurationSec <= 0.0) {
      return;
    }

    final int sessionId = _sessionId + MathConstants.intOne;
    _sessionId = sessionId;
    _activePulses = pulses;
    _activeTotalDurationSec = totalDurationSec;
    _hasAudioClock = false;
    _emit(
      TransmitVisualState(
        isTransmitting: true,
        isLampLit: false,
        activePulseIndex: MathConstants.intMinusOne,
        progress: 0.0,
        pulses: pulses,
        totalDurationSec: totalDurationSec,
      ),
    );

    try {
      await playbackService.playBytes(
        bytes: wavBytes,
        track: PlaybackTrack.isolated,
      );
    } catch (_) {
      if (sessionId == _sessionId) {
        await stop();
      }
      rethrow;
    }

    if (sessionId != _sessionId) {
      return;
    }

    _playbackSub = playbackService.stream.listen((PlaybackSnapshot snapshot) {
      if (sessionId != _sessionId) {
        return;
      }
      if (snapshot.activeTrack == PlaybackTrack.none && !snapshot.isPlaying) {
        if (_hasAudioClock) {
          unawaited(stop());
        }
        return;
      }
      if (snapshot.activeTrack == PlaybackTrack.isolated) {
        _hasAudioClock = true;
        _updateFromPosition(snapshot.positionSeconds);
      }
    });

    _stopwatch = Stopwatch()..start();
    _lampTimer = Timer.periodic(
      const Duration(milliseconds: TransmitConstants.lampTickMs),
      (_) => _handleFallbackTick(),
    );
  }

  /// Stops active CW transmission and turns off the visual signal lamp.
  Future<void> stop() async {
    _sessionId += MathConstants.intOne;
    await _playbackSub?.cancel();
    _playbackSub = null;
    _lampTimer?.cancel();
    _lampTimer = null;
    _stopwatch?.stop();
    _stopwatch = null;
    _activePulses = null;
    _activeTotalDurationSec = 0.0;
    _hasAudioClock = false;
    await playbackService.stop();
    _emit(TransmitVisualState.idle);
  }

  void _handleFallbackTick() {
    if (_hasAudioClock) {
      return;
    }
    final Stopwatch? sw = _stopwatch;
    if (sw == null) {
      return;
    }
    final double elapsedSec =
        sw.elapsedMicroseconds / Duration.microsecondsPerSecond;
    _updateFromPosition(elapsedSec);
  }

  void _updateFromPosition(double elapsedSec) {
    final List<TransmitPulse>? pulses = _activePulses;
    if (pulses == null) {
      return;
    }

    final double total = _activeTotalDurationSec;
    if (total <= 0.0 || elapsedSec >= total) {
      unawaited(stop());
      return;
    }

    final double clampedSec = elapsedSec < 0.0 ? 0.0 : elapsedSec;
    bool lit = false;
    int activeIdx = MathConstants.intMinusOne;
    for (int i = 0; i < pulses.length; i++) {
      final TransmitPulse pulse = pulses[i];
      if (clampedSec >= pulse.startSec && clampedSec <= pulse.endSec) {
        lit = true;
        activeIdx = i;
        break;
      }
      if (pulse.startSec > clampedSec) {
        break;
      }
    }

    final double progress =
        (clampedSec / total).clamp(0.0, MathConstants.doubleOne);
    _emit(
      TransmitVisualState(
        isTransmitting: true,
        isLampLit: lit,
        activePulseIndex: activeIdx,
        progress: progress,
        pulses: pulses,
        totalDurationSec: total,
      ),
    );
  }

  void _emit(TransmitVisualState next) {
    _currentState = next;
    if (!_stateController.isClosed) {
      _stateController.add(next);
    }
  }

  /// Cancels active timers and closes the state stream.
  Future<void> dispose() async {
    await _playbackSub?.cancel();
    _playbackSub = null;
    _lampTimer?.cancel();
    _lampTimer = null;
    _stopwatch?.stop();
    await _stateController.close();
  }
}

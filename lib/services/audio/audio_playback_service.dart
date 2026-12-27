import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

import '../../constants/audio_constants.dart';

/// Identifies which generated clip is currently loaded for playback.
enum PlaybackTrack {
  /// No track currently playing.
  none,

  /// Original surrounding audio clip around the detected Morse region.
  surrounding,

  /// Bandpass-isolated Morse tone audio clip.
  isolated,
}

/// Cross-platform audio playback controller exposing synchronized playhead state.
class AudioPlaybackService {
  /// Creates an [AudioPlaybackService].
  AudioPlaybackService({AudioPlayer? player})
      : _player = player ?? AudioPlayer() {
    _positionSub = _player.onPositionChanged.listen(_handlePositionChanged);
    _completeSub = _player.onPlayerComplete.listen((_) {
      _activeTrack = PlaybackTrack.none;
      _positionSec = 0.0;
      _stateController.add(currentSnapshot);
    });
    _stateSub = _player.onPlayerStateChanged.listen((PlayerState state) {
      _isPlaying = state == PlayerState.playing;
      if (state == PlayerState.stopped || state == PlayerState.completed) {
        _activeTrack = PlaybackTrack.none;
      }
      _stateController.add(currentSnapshot);
    });
  }

  final AudioPlayer _player;
  final StreamController<PlaybackSnapshot> _stateController =
      StreamController<PlaybackSnapshot>.broadcast();
  late final StreamSubscription<Duration> _positionSub;
  late final StreamSubscription<void> _completeSub;
  late final StreamSubscription<PlayerState> _stateSub;

  PlaybackTrack _activeTrack = PlaybackTrack.none;
  bool _isPlaying = false;
  double _positionSec = 0.0;

  /// Broadcast stream of playback state and playhead position updates.
  Stream<PlaybackSnapshot> get stream => _stateController.stream;

  /// Latest playback state snapshot.
  PlaybackSnapshot get currentSnapshot => PlaybackSnapshot(
        activeTrack: _activeTrack,
        isPlaying: _isPlaying,
        positionSeconds: _positionSec,
      );

  /// Plays the local WAV file at [filePath] associated with [track].
  Future<void> playFile({
    required String filePath,
    required PlaybackTrack track,
  }) async {
    await _player.stop();
    _activeTrack = track;
    _positionSec = 0.0;
    _isPlaying = true;
    _stateController.add(currentSnapshot);
    await _player.play(DeviceFileSource(filePath));
  }

  /// Plays in-memory WAV [bytes] directly (works across web and native targets).
  Future<void> playBytes({
    required Uint8List bytes,
    required PlaybackTrack track,
  }) async {
    await _player.stop();
    _activeTrack = track;
    _positionSec = 0.0;
    _isPlaying = true;
    _stateController.add(currentSnapshot);
    await _player.play(BytesSource(bytes, mimeType: AudioConstants.wavMimeType));
  }

  /// Seeks active playback to [seconds] from the beginning of the clip.
  Future<void> seek(double seconds) async {
    final double safeSec = seconds < 0.0 ? 0.0 : seconds;
    final Duration position = Duration(
      microseconds: (safeSec * Duration.microsecondsPerSecond).round(),
    );
    await _player.seek(position);
    _positionSec = safeSec;
    _stateController.add(currentSnapshot);
  }

  /// Stops active playback and resets the playhead.
  Future<void> stop() async {
    await _player.stop();
    _activeTrack = PlaybackTrack.none;
    _isPlaying = false;
    _positionSec = 0.0;
    _stateController.add(currentSnapshot);
  }

  void _handlePositionChanged(Duration duration) {
    _positionSec = duration.inMicroseconds / Duration.microsecondsPerSecond;
    _stateController.add(currentSnapshot);
  }

  /// Disposes underlying player subscriptions and resources.
  Future<void> dispose() async {
    await _positionSub.cancel();
    await _completeSub.cancel();
    await _stateSub.cancel();
    await _stateController.close();
    await _player.dispose();
  }
}

/// Immutable snapshot of current audio playback state.
class PlaybackSnapshot {
  /// Creates a [PlaybackSnapshot].
  const PlaybackSnapshot({
    required this.activeTrack,
    required this.isPlaying,
    required this.positionSeconds,
  });

  /// Which audio clip is currently active.
  final PlaybackTrack activeTrack;

  /// Whether playback is actively running.
  final bool isPlaying;

  /// Current playback offset within the clip in seconds.
  final double positionSeconds;
}

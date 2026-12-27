import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:morse_detect/models/encoded_morse_sequence.dart';
import 'package:morse_detect/services/audio/audio_playback_service.dart';
import 'package:morse_detect/services/audio/morse_transmitter.dart';

class _NoOpPlaybackService implements AudioPlaybackService {
  _NoOpPlaybackService({
    this.playCompleter,
    Stream<PlaybackSnapshot>? snapshotStream,
  }) : _snapshotStream =
            snapshotStream ?? const Stream<PlaybackSnapshot>.empty();

  final Completer<void>? playCompleter;
  final Stream<PlaybackSnapshot> _snapshotStream;
  int playBytesCallCount = 0;
  int stopCallCount = 0;

  @override
  PlaybackSnapshot get currentSnapshot => const PlaybackSnapshot(
        activeTrack: PlaybackTrack.none,
        isPlaying: false,
        positionSeconds: 0.0,
      );

  @override
  Stream<PlaybackSnapshot> get stream => _snapshotStream;

  @override
  Future<void> playFile({
    required String filePath,
    required PlaybackTrack track,
  }) async {}

  @override
  Future<void> playBytes({
    required Uint8List bytes,
    required PlaybackTrack track,
  }) async {
    playBytesCallCount += 1;
    if (playCompleter != null) {
      await playCompleter!.future;
    }
  }

  @override
  Future<void> seek(double seconds) async {}

  @override
  Future<void> stop() async {
    stopCallCount += 1;
  }

  @override
  Future<void> dispose() async {}
}

void main() {
  group('MorseTransmitter.transmitAudio', () {
    late _NoOpPlaybackService playback;
    late MorseTransmitter transmitter;

    setUp(() {
      playback = _NoOpPlaybackService();
      transmitter = MorseTransmitter(playbackService: playback);
    });

    tearDown(() async {
      await transmitter.dispose();
    });

    test('emits transmitting and lamp-lit states during pulse intervals',
        () async {
      final List<TransmitVisualState> events = <TransmitVisualState>[];
      final StreamSubscription<TransmitVisualState> sub =
          transmitter.stream.listen(events.add);
      addTearDown(sub.cancel);

      const List<TransmitPulse> pulses = <TransmitPulse>[
        TransmitPulse(
          startSec: 0.0,
          endSec: 0.35,
          symbol: '-',
          isDash: true,
          charIndex: 0,
        ),
      ];

      await transmitter.transmitAudio(
        wavBytes: Uint8List.fromList(<int>[1, 2, 3, 4]),
        pulses: pulses,
        totalDurationSec: 0.45,
      );

      expect(playback.playBytesCallCount, 1);
      expect(transmitter.currentState.isTransmitting, isTrue);
      expect(transmitter.currentState.pulses, hasLength(1));
      expect(transmitter.currentState.totalDurationSec, 0.45);

      await Future<void>.delayed(const Duration(milliseconds: 120));

      expect(
        events.any(
          (TransmitVisualState state) =>
              state.isTransmitting && state.isLampLit,
        ),
        isTrue,
      );

      await transmitter.stop();
      expect(transmitter.currentState.isTransmitting, isFalse);
      expect(transmitter.currentState.isLampLit, isFalse);
    });

    test('stays idle when pulses list is empty', () async {
      await transmitter.transmitAudio(
        wavBytes: Uint8List.fromList(<int>[1, 2, 3]),
        pulses: const <TransmitPulse>[],
        totalDurationSec: 0.5,
      );

      expect(playback.playBytesCallCount, 0);
      expect(transmitter.currentState.isTransmitting, isFalse);
      expect(transmitter.currentState.isLampLit, isFalse);
    });

    test('waits for playBytes and follows audio playback position stream',
        () async {
      final Completer<void> playCompleter = Completer<void>();
      final StreamController<PlaybackSnapshot> snapshots =
          StreamController<PlaybackSnapshot>.broadcast();
      addTearDown(snapshots.close);

      final _NoOpPlaybackService syncedPlayback = _NoOpPlaybackService(
        playCompleter: playCompleter,
        snapshotStream: snapshots.stream,
      );
      final MorseTransmitter syncedTx =
          MorseTransmitter(playbackService: syncedPlayback);
      addTearDown(syncedTx.dispose);

      const List<TransmitPulse> pulses = <TransmitPulse>[
        TransmitPulse(
          startSec: 0.2,
          endSec: 0.5,
          symbol: '-',
          isDash: true,
          charIndex: 0,
        ),
      ];

      final Future<void> txFuture = syncedTx.transmitAudio(
        wavBytes: Uint8List.fromList(<int>[1, 2, 3, 4]),
        pulses: pulses,
        totalDurationSec: 1.0,
      );

      // While audio player is still initializing, progress must remain at 0.0.
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(syncedTx.currentState.isTransmitting, isTrue);
      expect(syncedTx.currentState.progress, 0.0);
      expect(syncedTx.currentState.isLampLit, isFalse);

      playCompleter.complete();
      await txFuture;

      // Audio clock holds at 0.05s (before first pulse at 0.2s).
      snapshots.add(
        const PlaybackSnapshot(
          activeTrack: PlaybackTrack.isolated,
          isPlaying: true,
          positionSeconds: 0.05,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(syncedTx.currentState.progress, closeTo(0.05, 1e-6));
      expect(syncedTx.currentState.isLampLit, isFalse);

      // Audio clock advances into pulse interval.
      snapshots.add(
        const PlaybackSnapshot(
          activeTrack: PlaybackTrack.isolated,
          isPlaying: true,
          positionSeconds: 0.3,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(syncedTx.currentState.progress, closeTo(0.3, 1e-6));
      expect(syncedTx.currentState.isLampLit, isTrue);
      expect(syncedTx.currentState.activePulseIndex, 0);

      // Audio completion stops transmitter cleanly.
      snapshots.add(
        const PlaybackSnapshot(
          activeTrack: PlaybackTrack.none,
          isPlaying: false,
          positionSeconds: 0.0,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(syncedTx.currentState.isTransmitting, isFalse);
      expect(syncedTx.currentState.isLampLit, isFalse);
    });
  });
}

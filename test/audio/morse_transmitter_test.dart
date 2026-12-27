import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:morse_detect/models/encoded_morse_sequence.dart';
import 'package:morse_detect/services/audio/audio_playback_service.dart';
import 'package:morse_detect/services/audio/morse_transmitter.dart';

class _NoOpPlaybackService implements AudioPlaybackService {
  int playBytesCallCount = 0;
  int stopCallCount = 0;

  @override
  PlaybackSnapshot get currentSnapshot => const PlaybackSnapshot(
        activeTrack: PlaybackTrack.none,
        isPlaying: false,
        positionSeconds: 0.0,
      );

  @override
  Stream<PlaybackSnapshot> get stream =>
      const Stream<PlaybackSnapshot>.empty();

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
  }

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
  });
}

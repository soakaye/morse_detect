import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:morse_detect/constants/math_constants.dart';
import 'package:morse_detect/constants/transmit_constants.dart';
import 'package:morse_detect/constants/ui_strings.dart';
import 'package:morse_detect/models/analysis_config.dart';
import 'package:morse_detect/models/analysis_result.dart';
import 'package:morse_detect/models/audio_buffer.dart';
import 'package:morse_detect/models/morse_language.dart';
import 'package:morse_detect/services/analysis_pipeline.dart';
import 'package:morse_detect/services/audio/audio_playback_service.dart';
import 'package:morse_detect/services/audio/mic_recorder_service.dart';
import 'package:morse_detect/services/morse/abbreviation_repository.dart';
import 'package:morse_detect/services/morse/morse_encoder.dart';
import 'package:morse_detect/ui/screens/home_screen.dart';
import 'package:morse_detect/ui/theme/app_theme.dart';
import 'package:morse_detect/ui/widgets/conversation_tab.dart';
import 'package:morse_detect/ui/widgets/signal_lamp_widget.dart';

import '../test_constants.dart';

class _NoOpPlaybackService implements AudioPlaybackService {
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
  }) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

class _FakeMicRecorderService implements MicRecorderService {
  @override
  Stream<AudioBuffer> get autoCommitStream =>
      const Stream<AudioBuffer>.empty();

  @override
  Future<void> cancel() async {}

  @override
  Future<void> dispose() async {}

  @override
  bool get isRecording => false;

  @override
  Stream<double> get levelStream => const Stream<double>.empty();

  @override
  Future<void> startListening({
    required bool autoCommitEnabled,
    required double silenceTimeoutSec,
  }) async {}

  @override
  Future<AudioBuffer> stopAndCollect() async => AudioBuffer(
        samples: Float64List(0),
        sampleRateHz: TransmitConstants.micSampleRateHz,
        sourceLabel: UiStrings.sourceBadgeMic,
      );
}

AbbreviationRepository _inMemoryRepo() {
  final Map<String, String> store = <String, String>{};
  return AbbreviationRepository(
    reader: (String k) async => store[k],
    writer: (String k, String v) async {
      store[k] = v;
    },
  );
}

void main() {
  group('HomeScreen 4-tab widget tests', () {
    testWidgets('renders expanded sentences in Analyze and navigates all 4 tabs on desktop and mobile',
        (WidgetTester tester) async {
      final encoded = MorseEncoder.encode(
        text: TestConstants.abbrevSampleEnglish,
        language: MorseLanguage.english,
        carrierHz: TestConstants.encoderTestFreqHz,
        wpm: TestConstants.encoderTestWpm,
      );
      final AudioBuffer buffer = AudioBuffer(
        samples: encoded.pcmSamples,
        sampleRateHz: encoded.sampleRateHz,
        sourceLabel: TestConstants.testSourceLabel,
      );
      final AnalysisResult result = AnalysisPipeline.runSync(
        buffer: buffer,
        config: const AnalysisConfig(),
      );

      for (final Size viewport in const <Size>[
        Size(
          TestConstants.desktopViewportWidth,
          TestConstants.desktopViewportHeight,
        ),
        Size(
          TestConstants.mobileViewportWidth,
          TestConstants.mobileViewportHeight,
        ),
      ]) {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = MathConstants.doubleOne;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme(),
            home: HomeScreen(
              key: ValueKey<Size>(viewport),
              isDarkMode: true,
              onToggleTheme: () {},
              playbackService: _NoOpPlaybackService(),
              micRecorderService: _FakeMicRecorderService(),
              abbreviationRepository: _inMemoryRepo(),
              initialBuffer: buffer,
              initialResult: result,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tab 1: Analyze shows decoded Morse and expanded English sentence.
        expect(find.text(UiStrings.decodedResultsHeader), findsOneWidget);
        expect(find.text(UiStrings.expandedEnglishLabel), findsOneWidget);
        expect(find.text(UiStrings.expandedJapaneseLabel), findsOneWidget);
        expect(
          find.textContaining(TestConstants.abbrevExpectedEnglishSub),
          findsWidgets,
        );

        // Tab 2: Transmit
        await tester.tap(find.text(UiStrings.tabTransmit));
        await tester.pumpAndSettle();
        expect(find.text(UiStrings.transmitHeader), findsOneWidget);
        await tester.enterText(
          find.byType(TextField).first,
          TestConstants.txSampleMessage,
        );
        await tester.pumpAndSettle();
        expect(find.text('TNX'), findsOneWidget);

        // Tab 3: Conversation
        await tester.tap(find.text(UiStrings.tabConversation));
        await tester.pumpAndSettle();
        expect(find.text(UiStrings.micStartButton), findsOneWidget);
        expect(find.text(UiStrings.fileRxButton), findsOneWidget);
        await tester.enterText(
          find.byType(TextField).last,
          TestConstants.convReplyMessage,
        );
        await tester.tap(find.text(UiStrings.sendTransmitButton));
        await tester.pumpAndSettle();
        expect(find.text(UiStrings.sourceBadgeTx), findsOneWidget);

        final Finder convTab = find.byType(ConversationTab);
        final Finder convStopButton = find.descendant(
          of: convTab,
          matching: find.text(UiStrings.stopTransmitButton),
        );
        if (convStopButton.evaluate().isNotEmpty) {
          await tester.tap(convStopButton.first);
          await tester.pumpAndSettle();
        }
        final Finder replayButton = find.descendant(
          of: convTab,
          matching: find.text(UiStrings.replayAudioTooltip),
        );
        await tester.ensureVisible(replayButton);
        await tester.tap(replayButton);
        await tester.pump();
        expect(
          find.descendant(
            of: convTab,
            matching: find.byType(SignalLampWidget),
          ),
          findsOneWidget,
        );
        expect(convStopButton, findsWidgets);
        await tester.tap(convStopButton.first);
        await tester.pumpAndSettle();

        // Tab 4: Abbreviations
        await tester.tap(find.text(UiStrings.tabAbbreviations));
        await tester.pumpAndSettle();
        expect(
          find.textContaining(UiStrings.abbreviationsHeader),
          findsOneWidget,
        );
        expect(find.text(UiStrings.addAbbreviationButton), findsOneWidget);
      }

      tester.view.resetPhysicalSize();
    });
  });
}

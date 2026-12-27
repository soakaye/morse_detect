import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:morse_detect/constants/math_constants.dart';
import 'package:morse_detect/constants/ui_strings.dart';
import 'package:morse_detect/models/analysis_config.dart';
import 'package:morse_detect/models/analysis_result.dart';
import 'package:morse_detect/models/audio_buffer.dart';
import 'package:morse_detect/services/analysis_pipeline.dart';
import 'package:morse_detect/services/audio/audio_playback_service.dart';
import 'package:morse_detect/ui/screens/home_screen.dart';
import 'package:morse_detect/ui/theme/app_theme.dart';

import '../fixtures/synthetic_morse_generator.dart';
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

void main() {
  group('HomeScreen widget tests', () {
    testWidgets('renders empty state and switches between File and URL tabs',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(
        TestConstants.desktopViewportWidth,
        TestConstants.desktopViewportHeight,
      );
      tester.view.devicePixelRatio = MathConstants.doubleOne;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme(),
          home: HomeScreen(
            isDarkMode: true,
            onToggleTheme: () {},
            playbackService: _NoOpPlaybackService(),
          ),
        ),
      );

      expect(find.text(UiStrings.appTitle), findsOneWidget);
      expect(find.text(UiStrings.emptyStateTitle), findsOneWidget);
      expect(find.text(UiStrings.selectAudioFileButton), findsOneWidget);

      await tester.tap(find.text(UiStrings.tabAudioUrl));
      await tester.pumpAndSettle();

      expect(find.text(UiStrings.urlFieldLabel), findsOneWidget);
    });

    testWidgets(
        'renders International Morse, Japanese Wabun, and surrounding charts on desktop and mobile',
        (WidgetTester tester) async {
      final AudioBuffer buffer = SyntheticMorseGenerator.generate(
        pattern: TestConstants.patternWabunGakkou,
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
              isDarkMode: true,
              onToggleTheme: () {},
              playbackService: _NoOpPlaybackService(),
              initialBuffer: buffer,
              initialResult: result,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(UiStrings.decodedResultsHeader), findsOneWidget);
        expect(find.text(UiStrings.signalChartsHeader), findsOneWidget);
        expect(
          find.text(TestConstants.expectedWabunGakkouComposed),
          findsOneWidget,
        );
        expect(find.text(UiStrings.playSurroundingButton), findsOneWidget);
        expect(find.text(UiStrings.playIsolatedButton), findsOneWidget);
      }

      tester.view.resetPhysicalSize();
    });
  });
}

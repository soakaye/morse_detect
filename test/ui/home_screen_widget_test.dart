import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:morse_detect/constants/math_constants.dart';
import 'package:morse_detect/constants/signal_constants.dart';
import 'package:morse_detect/constants/transmit_constants.dart';
import 'package:morse_detect/constants/ui_strings.dart';
import 'package:morse_detect/models/analysis_config.dart';
import 'package:morse_detect/models/analysis_result.dart';
import 'package:morse_detect/models/audio_buffer.dart';
import 'package:morse_detect/models/encoded_morse_sequence.dart';
import 'package:morse_detect/models/morse_block_result.dart';
import 'package:morse_detect/models/morse_decode_result.dart';
import 'package:morse_detect/models/morse_language.dart';
import 'package:morse_detect/models/translation_language.dart';
import 'package:morse_detect/models/translation_models.dart';
import 'package:morse_detect/models/waveform_plot_data.dart';
import 'package:morse_detect/services/analysis_pipeline.dart';
import 'package:morse_detect/services/audio/audio_playback_service.dart';
import 'package:morse_detect/services/audio/demo_morse_synthesizer.dart';
import 'package:morse_detect/services/audio/mic_recorder_service.dart';
import 'package:morse_detect/services/audio/morse_transmitter.dart';
import 'package:morse_detect/services/morse/abbreviation_repository.dart';
import 'package:morse_detect/services/morse/morse_encoder.dart';
import 'package:morse_detect/services/translation/conversation_translation_service.dart';
import 'package:morse_detect/services/translation/mlkit_translator_bridge.dart';
import 'package:morse_detect/services/translation/translation_settings_repository.dart';
import 'package:morse_detect/ui/screens/home_screen.dart';
import 'package:morse_detect/ui/theme/app_theme.dart';
import 'package:morse_detect/ui/widgets/app_disclaimer_footer.dart';
import 'package:morse_detect/ui/widgets/conversation_tab.dart';
import 'package:morse_detect/ui/widgets/detected_blocks_panel.dart';
import 'package:morse_detect/ui/widgets/input_source_panel.dart';
import 'package:morse_detect/ui/widgets/offline_models_dialog.dart';
import 'package:morse_detect/ui/widgets/signal_charts_panel.dart';
import 'package:morse_detect/ui/widgets/signal_lamp_widget.dart';

import '../test_constants.dart';

class _SyncAnalysisPipeline extends AnalysisPipeline {
  const _SyncAnalysisPipeline();

  @override
  Future<AnalysisResult> analyze({
    required AudioBuffer buffer,
    required AnalysisConfig config,
  }) async {
    return AnalysisPipeline.runSync(buffer: buffer, config: config);
  }
}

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
  Future<void> seek(double seconds) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

class _FakeMicRecorderService implements MicRecorderService {
  _FakeMicRecorderService({Stream<AudioBuffer>? autoCommitStream})
      : _autoCommitStream =
            autoCommitStream ?? const Stream<AudioBuffer>.empty();

  final Stream<AudioBuffer> _autoCommitStream;

  @override
  Stream<AudioBuffer> get autoCommitStream => _autoCommitStream;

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

TranslationSettingsRepository _inMemoryTranslationRepo() {
  final Map<String, String> store = <String, String>{};
  return TranslationSettingsRepository(
    reader: (String k) async => store[k],
    writer: (String k, String v) async {
      store[k] = v;
    },
  );
}

class _FakeOfflineBackend implements OfflineTranslatorBackend {
  _FakeOfflineBackend({this.supported = false});

  final bool supported;
  final Set<TranslationLanguage> downloaded = <TranslationLanguage>{};

  @override
  bool get isSupported => supported;

  @override
  Future<bool> isModelDownloaded(TranslationLanguage language) async =>
      downloaded.contains(language);

  @override
  Future<bool> downloadModel(TranslationLanguage language) async {
    downloaded.add(language);
    return true;
  }

  @override
  Future<bool> deleteModel(TranslationLanguage language) async {
    return downloaded.remove(language);
  }

  @override
  Future<String> translate({
    required String text,
    required TranslationLanguage source,
    required TranslationLanguage target,
  }) async =>
      'MLKIT_TRANSLATED';

  @override
  Future<void> dispose() async {}
}

class _FakeConversationTranslationService
    extends ConversationTranslationService {
  _FakeConversationTranslationService({
    required bool supportsOffline,
    this.failRxOnce = false,
    this.rxText = 'ありがとう',
    this.txResultText = 'Thank you',
    this.txMorseReady,
    this.txUnencodable = const <String>[],
    this.engine = TranslationEngine.googleFree,
  }) : super(offlineBackend: _FakeOfflineBackend(supported: supportsOffline));

  bool failRxOnce;
  final String rxText;
  final String txResultText;
  final String? txMorseReady;
  final List<String> txUnencodable;
  final TranslationEngine engine;

  @override
  Future<TranslationResult> translateForReceive({
    required String text,
    required MorseLanguage morseLanguage,
    required TranslationLanguage userLanguage,
  }) async {
    if (failRxOnce) {
      failRxOnce = false;
      throw const FormatException('Simulated network failure');
    }
    return TranslationResult(
      translatedText: rxText,
      sourceLanguage: TranslationLanguageX.fromMorseLanguage(morseLanguage),
      targetLanguage: userLanguage,
      engine: engine,
    );
  }

  @override
  Future<TranslationResult> translateForTransmit({
    required String text,
    required TranslationLanguage userLanguage,
    required MorseLanguage morseLanguage,
  }) async {
    return TranslationResult(
      translatedText: txResultText,
      sourceLanguage: userLanguage,
      targetLanguage: TranslationLanguageX.fromMorseLanguage(morseLanguage),
      engine: engine,
      morseReadyText: txMorseReady ?? txResultText,
      unencodableWabunChars: txUnencodable,
    );
  }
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

        // Expand Signal & Timing Parameters to verify manual DSP controls render.
        await tester.tap(find.text(UiStrings.advancedParametersHeader));
        await tester.pumpAndSettle();
        expect(find.text(UiStrings.highPassCutoffLabel), findsOneWidget);
        expect(find.text(UiStrings.lowPassCutoffLabel), findsOneWidget);
        expect(find.text(UiStrings.bandpassWidthLabel), findsOneWidget);
        expect(find.text(UiStrings.harmonicRejectionLabel), findsOneWidget);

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

    testWidgets(
        'displays DetectedBlocksPanel for 2-block QSO and switches active block',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(
        TestConstants.desktopViewportWidth,
        TestConstants.desktopViewportHeight,
      );
      tester.view.devicePixelRatio = MathConstants.doubleOne;

      final AudioBuffer demoBuffer = DemoMorseSynthesizer.createDemoBuffer();
      final AnalysisResult result = AnalysisPipeline.runSync(
        buffer: demoBuffer,
        config: const AnalysisConfig(),
      );
      expect(result.blockCount, 2);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme(),
          home: HomeScreen(
            isDarkMode: true,
            onToggleTheme: () {},
            playbackService: _NoOpPlaybackService(),
            micRecorderService: _FakeMicRecorderService(),
            abbreviationRepository: _inMemoryRepo(),
            initialBuffer: demoBuffer,
            initialResult: result,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DetectedBlocksPanel), findsOneWidget);
      expect(find.text('${UiStrings.blockLabelPrefix}1'), findsOneWidget);
      expect(find.text('${UiStrings.blockLabelPrefix}2'), findsOneWidget);
      expect(find.text(UiStrings.allBlocksSummaryTitle), findsOneWidget);
      expect(find.text(UiStrings.shortPlaySurrounding), findsNWidgets(2));
      expect(find.text(UiStrings.shortPlayIsolated), findsNWidgets(2));

      await tester.tap(find.text('${UiStrings.blockLabelPrefix}2'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          '${UiStrings.blockLabelPrefix}2${UiStrings.blockOfSeparator}2',
        ),
        findsOneWidget,
      );

      // Playing isolated clip directly from Block #1 card switches selection to #1.
      await tester.tap(find.text(UiStrings.shortPlayIsolated).first);
      await tester.pumpAndSettle();
      expect(
        find.text(
          '${UiStrings.blockLabelPrefix}1${UiStrings.blockOfSeparator}2',
        ),
        findsOneWidget,
      );

      tester.view.resetPhysicalSize();
    });

    testWidgets(
        'splits multi-block Conversation RX into bubbles and inspects Block #2',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(
        TestConstants.desktopViewportWidth,
        TestConstants.desktopViewportHeight,
      );
      tester.view.devicePixelRatio = MathConstants.doubleOne;

      final StreamController<AudioBuffer> rxController =
          StreamController<AudioBuffer>.broadcast();
      addTearDown(rxController.close);
      final AudioBuffer demoBuffer = DemoMorseSynthesizer.createDemoBuffer();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme(),
          home: HomeScreen(
            isDarkMode: true,
            onToggleTheme: () {},
            analysisPipeline: const _SyncAnalysisPipeline(),
            playbackService: _NoOpPlaybackService(),
            micRecorderService: _FakeMicRecorderService(
              autoCommitStream: rxController.stream,
            ),
            abbreviationRepository: _inMemoryRepo(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(UiStrings.tabConversation));
      await tester.pumpAndSettle();

      rxController.add(demoBuffer);
      await tester.pumpAndSettle();

      expect(find.text(UiStrings.sourceBadgeMic), findsNWidgets(2));
      final Finder inspectButtons = find.text(UiStrings.inspectWaveformButton);
      expect(inspectButtons, findsNWidgets(2));

      await tester.ensureVisible(inspectButtons.last);
      await tester.tap(inspectButtons.last);
      await tester.pumpAndSettle();

      expect(find.byType(DetectedBlocksPanel), findsOneWidget);
      expect(
        find.text(
          '${UiStrings.blockLabelPrefix}2${UiStrings.blockOfSeparator}2',
        ),
        findsOneWidget,
      );

      tester.view.resetPhysicalSize();
    });

    testWidgets(
        'auto-translates RX bubbles, supports Retry, and translates TX preview',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(
        TestConstants.desktopViewportWidth,
        TestConstants.desktopViewportHeight,
      );
      tester.view.devicePixelRatio = MathConstants.doubleOne;

      final StreamController<AudioBuffer> rxController =
          StreamController<AudioBuffer>.broadcast();
      addTearDown(rxController.close);

      final encoded = MorseEncoder.encode(
        text: 'CQ',
        language: MorseLanguage.english,
        carrierHz: TestConstants.encoderTestFreqHz,
        wpm: TestConstants.encoderTestWpm,
      );
      final AudioBuffer cqBuffer = AudioBuffer(
        samples: encoded.pcmSamples,
        sampleRateHz: encoded.sampleRateHz,
        sourceLabel: TestConstants.testSourceLabel,
      );

      final _FakeConversationTranslationService fakeService =
          _FakeConversationTranslationService(
        supportsOffline: false,
        failRxOnce: true,
        rxText: '各局呼び出し',
        txResultText: 'Hello friend',
      );
      final TranslationSettingsRepository settingsRepo =
          _inMemoryTranslationRepo();
      await settingsRepo.save(
        const TranslationSettings(userLanguage: TranslationLanguage.japanese),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme(),
          home: HomeScreen(
            isDarkMode: true,
            onToggleTheme: () {},
            analysisPipeline: const _SyncAnalysisPipeline(),
            playbackService: _NoOpPlaybackService(),
            micRecorderService: _FakeMicRecorderService(
              autoCommitStream: rxController.stream,
            ),
            abbreviationRepository: _inMemoryRepo(),
            translationService: fakeService,
            translationSettingsRepository: settingsRepo,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(UiStrings.tabConversation));
      await tester.pumpAndSettle();

      // Receive fails once and shows Retry button.
      rxController.add(cqBuffer);
      await tester.pumpAndSettle();
      expect(find.text(UiStrings.retryTranslateButton), findsOneWidget);

      // Tapping Retry succeeds and displays translated text + engine badge.
      await tester.tap(find.text(UiStrings.retryTranslateButton));
      await tester.pumpAndSettle();
      expect(find.text('各局呼び出し'), findsOneWidget);
      expect(find.text(UiStrings.engineBadgeGoogle), findsOneWidget);

      // TX preview mode: primary button is Translate (not Send TX) until preview opens.
      await tester.enterText(find.byType(TextField).last, 'こんにちは');
      expect(find.text(UiStrings.translateButton), findsOneWidget);
      expect(find.text(UiStrings.sendTransmitButton), findsNothing);
      await tester.tap(find.text(UiStrings.translateButton));
      await tester.pumpAndSettle();
      expect(find.text(UiStrings.txPreviewLabel), findsOneWidget);
      expect(find.text('Hello friend'), findsOneWidget);
      expect(find.text(UiStrings.sendTransmitButton), findsOneWidget);

      await tester.tap(find.text(UiStrings.sendTransmitButton));
      await tester.pumpAndSettle();
      expect(
        find.text('${UiStrings.originalInputPrefix}こんにちは'),
        findsOneWidget,
      );
      expect(find.text('Hello friend'), findsOneWidget);

      tester.view.resetPhysicalSize();
    });

    testWidgets(
        'shows Wabun Kanji warning in auto-send mode and clears after Kana edit',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(
        TestConstants.desktopViewportWidth,
        TestConstants.desktopViewportHeight,
      );
      tester.view.devicePixelRatio = MathConstants.doubleOne;

      final _FakeConversationTranslationService fakeService =
          _FakeConversationTranslationService(
        supportsOffline: true,
        txResultText: '東京',
        txMorseReady: '東京',
        txUnencodable: const <String>['東', '京'],
        engine: TranslationEngine.mlKitOffline,
      );
      final TranslationSettingsRepository settingsRepo =
          _inMemoryTranslationRepo();
      await settingsRepo.save(
        const TranslationSettings(
          userLanguage: TranslationLanguage.english,
          autoSendTranslatedTx: true,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme(),
          home: HomeScreen(
            isDarkMode: true,
            onToggleTheme: () {},
            playbackService: _NoOpPlaybackService(),
            micRecorderService: _FakeMicRecorderService(),
            abbreviationRepository: _inMemoryRepo(),
            translationService: fakeService,
            translationSettingsRepository: settingsRepo,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(UiStrings.tabConversation));
      await tester.pumpAndSettle();

      // Switch Morse mode to Japanese (Wabun).
      await tester.tap(find.text(UiStrings.languageJapanese));
      await tester.pumpAndSettle();

      // Offline Models button is visible on mobile-supported backends.
      expect(find.text(UiStrings.offlineModelsButton), findsOneWidget);
      await tester.tap(find.text(UiStrings.offlineModelsButton));
      await tester.pumpAndSettle();
      expect(find.byType(OfflineModelsDialog), findsOneWidget);
      await tester.tap(find.text(UiStrings.downloadModelButton).first);
      await tester.pumpAndSettle();
      expect(find.text(UiStrings.modelStatusDownloaded), findsOneWidget);
      await tester.tap(find.text(UiStrings.closeButton));
      await tester.pumpAndSettle();
      // Allow the model-download SnackBar to dismiss before tapping Send TX.
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();

      // Auto-send pauses when Wabun Kanji cannot be encoded.
      await tester.enterText(find.byType(TextField).last, 'Tokyo');
      await tester.tap(find.text(UiStrings.sendTransmitButton));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(UiStrings.wabunKanjiWarningPrefix),
        findsOneWidget,
      );

      // Edit preview to Katakana -> warning disappears.
      await tester.enterText(find.byType(TextField).first, 'トウキョウ');
      await tester.pumpAndSettle();
      expect(
        find.textContaining(UiStrings.wabunKanjiWarningPrefix),
        findsNothing,
      );

      tester.view.resetPhysicalSize();
    });

    testWidgets(
        'InputSourcePanel gates demo selector to debug flag and synthesizes presets',
        (WidgetTester tester) async {
      final TextEditingController urlCtrl = TextEditingController();
      final TextEditingController startCtrl = TextEditingController();
      final TextEditingController durCtrl = TextEditingController();
      addTearDown(urlCtrl.dispose);
      addTearDown(startCtrl.dispose);
      addTearDown(durCtrl.dispose);

      // Hidden when showDemoSelector is false (release build behavior).
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: InputSourcePanel(
              mode: InputSourceMode.file,
              selectedFileLabel: null,
              urlController: urlCtrl,
              clipStartController: startCtrl,
              clipDurationController: durCtrl,
              isBusy: false,
              onModeChanged: (_) {},
              onPickFile: () {},
              onAnalyze: () {},
              onLoadDemoSample: () {},
              showDemoSelector: false,
              demoOptions: DemoSampleOption.builtInOptions,
              selectedDemoId: SignalConstants.demoPresetIdWabunIntl,
            ),
          ),
        ),
      );
      expect(find.text(UiStrings.demoSampleSelectorLabel), findsNothing);
      expect(find.text(UiStrings.loadDemoSampleButton), findsNothing);

      // Shown and selectable when showDemoSelector is true (debug build behavior).
      String? pickedDemoId;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: InputSourcePanel(
              mode: InputSourceMode.file,
              selectedFileLabel: null,
              urlController: urlCtrl,
              clipStartController: startCtrl,
              clipDurationController: durCtrl,
              isBusy: false,
              onModeChanged: (_) {},
              onPickFile: () {},
              onAnalyze: () {},
              onLoadDemoSample: () {},
              showDemoSelector: true,
              demoOptions: DemoSampleOption.builtInOptions,
              selectedDemoId: SignalConstants.demoPresetIdWabunIntl,
              onDemoSelected: (String id) => pickedDemoId = id,
            ),
          ),
        ),
      );
      expect(find.text(UiStrings.demoSampleSelectorLabel), findsOneWidget);
      expect(find.text(UiStrings.loadDemoSampleButton), findsOneWidget);

      await tester.tap(find.text(UiStrings.demoSampleLabelWabunIntl));
      await tester.pumpAndSettle();
      await tester.tap(find.text(UiStrings.demoSampleLabelSos).last);
      await tester.pumpAndSettle();
      expect(pickedDemoId, SignalConstants.demoPresetIdSos);

      // Every built-in preset produces a distinct non-empty buffer.
      final Set<String> labels = <String>{};
      for (final DemoSamplePreset preset in DemoSamplePreset.values) {
        final AudioBuffer buffer =
            DemoMorseSynthesizer.createBufferForPreset(preset);
        expect(buffer.samples.isNotEmpty, isTrue);
        labels.add(buffer.sourceLabel);
      }
      expect(labels.length, DemoSamplePreset.values.length);
    });

    testWidgets(
        'Conversation tab Sample RX inserts decoded received bubble with RX Sample badge',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme(),
          home: HomeScreen(
            isDarkMode: true,
            onToggleTheme: () {},
            analysisPipeline: const _SyncAnalysisPipeline(),
            playbackService: _NoOpPlaybackService(),
            micRecorderService: _FakeMicRecorderService(),
            abbreviationRepository: _inMemoryRepo(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(UiStrings.tabConversation));
      await tester.pumpAndSettle();

      expect(find.text(UiStrings.sampleRxButton), findsOneWidget);
      await tester.tap(find.byTooltip(UiStrings.sampleRxTooltip));
      await tester.pumpAndSettle();
      await tester.tap(find.text(UiStrings.demoSampleLabelIntl));
      await tester.pumpAndSettle();

      expect(find.text(UiStrings.sourceBadgeDemo), findsOneWidget);
      expect(find.text(UiStrings.inspectWaveformButton), findsOneWidget);

      tester.view.resetPhysicalSize();
    });

    testWidgets(
        'SignalLampWidget renders MorseSignalProgressBar instead of LinearProgressIndicator',
        (WidgetTester tester) async {
      const TransmitVisualState state = TransmitVisualState(
        isTransmitting: true,
        isLampLit: true,
        activePulseIndex: 1,
        progress: 0.45,
        totalDurationSec: 1.0,
        pulses: <TransmitPulse>[
          TransmitPulse(
            startSec: 0.1,
            endSec: 0.2,
            symbol: '.',
            isDash: false,
            charIndex: 0,
          ),
          TransmitPulse(
            startSec: 0.3,
            endSec: 0.6,
            symbol: '-',
            isDash: true,
            charIndex: 0,
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme(),
          home: const Scaffold(
            body: Center(
              child: SignalLampWidget(visualState: state),
            ),
          ),
        ),
      );

      expect(find.byType(MorseSignalProgressBar), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);

      // Uniform dot/dash pixel length across dot+dash and dash-only sequences.
      final double dotDashScale =
          MorseSignalProgressBar.computePixelsPerSecond(state.pulses);
      expect(
        dotDashScale * 0.1,
        closeTo(TransmitConstants.morseDotWidthPx, 1e-6),
      );
      final double dashOnlyScale =
          MorseSignalProgressBar.computePixelsPerSecond(
        const <TransmitPulse>[
          TransmitPulse(
            startSec: 0.0,
            endSec: 0.3,
            symbol: '-',
            isDash: true,
            charIndex: 0,
          ),
        ],
      );
      expect(dashOnlyScale, closeTo(dotDashScale, 1e-6));

      // Long sequence scrolls horizontally and follows playhead.
      final List<TransmitPulse> longPulses = List<TransmitPulse>.generate(
        40,
        (int i) => TransmitPulse(
          startSec: i * 0.2,
          endSec: i * 0.2 + 0.1,
          symbol: '.',
          isDash: false,
          charIndex: i,
        ),
      );
      final TransmitVisualState longState = TransmitVisualState(
        isTransmitting: true,
        isLampLit: true,
        activePulseIndex: 30,
        progress: 0.75,
        totalDurationSec: 8.0,
        pulses: longPulses,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme(),
          home: Scaffold(
            body: SizedBox(
              width: 240.0,
              child: MorseSignalProgressBar(visualState: longState),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final ScrollableState scrollable =
          tester.state<ScrollableState>(find.byType(Scrollable));
      expect(scrollable.position.maxScrollExtent, greaterThan(0.0));
      expect(scrollable.position.pixels, greaterThan(0.0));
    });

    testWidgets('renders Japanese UI labels when Locale is ja',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme(),
          locale: const Locale('ja'),
          supportedLocales: const <Locale>[Locale('en'), Locale('ja')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: HomeScreen(
            isDarkMode: true,
            onToggleTheme: () {},
            playbackService: _NoOpPlaybackService(),
            micRecorderService: _FakeMicRecorderService(),
            abbreviationRepository: _inMemoryRepo(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('モールス信号ディテクタ'), findsOneWidget);
    });

    testWidgets(
        'Conversation clear history requires confirmation and Abbreviations shows empty search state',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(
        TestConstants.desktopViewportWidth,
        TestConstants.desktopViewportHeight,
      );
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme(),
          home: HomeScreen(
            isDarkMode: true,
            onToggleTheme: () {},
            playbackService: _NoOpPlaybackService(),
            micRecorderService: _FakeMicRecorderService(),
            abbreviationRepository: _inMemoryRepo(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Send a message, tap Clear History, verify dialog appears and Cancel keeps it.
      await tester.tap(find.text(UiStrings.tabConversation));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'CQ');
      await tester.tap(find.text(UiStrings.sendTransmitButton));
      await tester.pumpAndSettle();
      expect(find.text(UiStrings.sourceBadgeTx), findsOneWidget);

      await tester.tap(find.byTooltip(UiStrings.clearConversationTooltip));
      await tester.pumpAndSettle();
      expect(find.text(UiStrings.confirmClearHistoryTitle), findsOneWidget);
      await tester.tap(find.text(UiStrings.cancelButton));
      await tester.pumpAndSettle();
      expect(find.text(UiStrings.sourceBadgeTx), findsOneWidget);

      // Confirm Clear removes it.
      await tester.tap(find.byTooltip(UiStrings.clearConversationTooltip));
      await tester.pumpAndSettle();
      await tester.tap(find.text(UiStrings.clearConfirmButton));
      await tester.pumpAndSettle();
      expect(find.text(UiStrings.sourceBadgeTx), findsNothing);

      // Abbreviations empty search state.
      await tester.tap(find.text(UiStrings.tabAbbreviations));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'ZZZ_NO_MATCH_999');
      await tester.pumpAndSettle();
      expect(find.text(UiStrings.emptySearchTitle), findsOneWidget);
      expect(find.text(UiStrings.clearSearchButton), findsOneWidget);

      tester.view.resetPhysicalSize();
    });

    testWidgets(
        'DetectedBlocksPanel centers selected block card when tapping timeline indicator',
        (WidgetTester tester) async {
      final List<MorseBlockResult> blocks = List<MorseBlockResult>.generate(
        8,
        (int i) => MorseBlockResult(
          blockIndex: i,
          carrierFrequencyHz: 800.0 + i * 50.0,
          pulses: const [],
          decodeResult: const MorseDecodeResult(
            wordGroups: <List<String>>[
              <String>['...'],
            ],
            flatGroups: <String>['...'],
            joinedPattern: '...',
            formattedPattern: '...',
            internationalGrouped: 'S',
            internationalJoined: 'S',
            wabunComposed: 'S',
            wabunRawGrouped: 'S',
            wabunJoined: 'S',
            estimatedWpm: 18.0,
            effectiveDashThresholdMs: 130.0,
            effectiveCharGapMs: 100.0,
            effectiveWordGapMs: 280.0,
          ),
          plotData: WaveformPlotData(
            windowStartSec: i * 10.0,
            windowEndSec: i * 10.0 + 4.0,
            signalStartSec: i * 10.0 + 1.0,
            signalEndSec: i * 10.0 + 3.0,
            waveformTimesSec: Float64List(0),
            waveformMinValues: Float64List(0),
            waveformMaxValues: Float64List(0),
            envelopeTimesSec: Float64List(0),
            envelopeValues: Float64List(0),
            envelopeThreshold: 0.5,
            envelopePeak: 1.0,
            spectrogramTimesSec: Float64List(0),
            spectrogramFreqsHz: Float64List(0),
            spectrogramDbMatrix: Float64List(0),
            spectrogramDisplayMaxHz: 3000.0,
          ),
          surroundingWavBytes: Uint8List(0),
          isolatedWavBytes: Uint8List(0),
        ),
      );
      final AnalysisResult result = AnalysisResult.fromBlocks(
        sourceLabel: 'multi_test.wav',
        sampleRateHz: 16000,
        totalDurationSec: 80.0,
        baseOffsetSeconds: 0.0,
        blocks: blocks,
      );

      int selectedIndex = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme(),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 520.0,
                child: StatefulBuilder(
                  builder: (BuildContext context, StateSetter setState) {
                    return DetectedBlocksPanel(
                      result: result,
                      selectedBlockIndex: selectedIndex,
                      abbreviations: const [],
                      onSelectBlock: (int idx) {
                        setState(() {
                          selectedIndex = idx;
                        });
                      },
                      onCopyText: (_) {},
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final Finder timelineBar = find.descendant(
        of: find.byType(DetectedBlocksPanel),
        matching: find.byType(GestureDetector).first,
      );
      final Rect barRect = tester.getRect(timelineBar);
      // Block #5 spans 51.0..53.0s inside 0.0..80.0s -> ratio ~0.65.
      final Offset tapPos = Offset(
        barRect.left + barRect.width * (52.0 / 80.0),
        barRect.center.dy,
      );
      await tester.tapAt(tapPos);
      await tester.pumpAndSettle();

      expect(selectedIndex, 5);
      final Finder blockStrip = find.descendant(
        of: find.byType(DetectedBlocksPanel),
        matching: find.byType(SingleChildScrollView),
      );
      final ScrollableState scrollable = tester.state<ScrollableState>(
        find.descendant(
          of: blockStrip,
          matching: find.byType(Scrollable),
        ).first,
      );
      final Rect viewportRect = tester.getRect(blockStrip);
      final Rect cardRect = tester.getRect(
        find.ancestor(
          of: find.text('${UiStrings.blockLabelPrefix}6'),
          matching: find.byType(InkWell),
        ),
      );
      expect(scrollable.position.pixels, greaterThan(0.0));
      expect(cardRect.center.dx, closeTo(viewportRect.center.dx, 2.0));
    });

    testWidgets(
        'DetectedBlocksPanel allows dragging a time range on the timeline to re-analyze',
        (WidgetTester tester) async {
      final AudioBuffer demoBuffer = DemoMorseSynthesizer.createDemoBuffer();
      final AnalysisResult result = AnalysisPipeline.runSync(
        buffer: demoBuffer,
        config: const AnalysisConfig(),
      );

      double? requestedStart;
      double? requestedEnd;
      bool resetCalled = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme(),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 600.0,
                child: DetectedBlocksPanel(
                  result: result,
                  selectedBlockIndex: 0,
                  abbreviations: const [],
                  isRangeFiltered: true,
                  onSelectBlock: (_) {},
                  onCopyText: (_) {},
                  onReanalyzeRange: (double start, double end) {
                    requestedStart = start;
                    requestedEnd = end;
                  },
                  onResetFullTrack: () {
                    resetCalled = true;
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final Finder timelineBar = find.descendant(
        of: find.byType(DetectedBlocksPanel),
        matching: find.byType(GestureDetector).first,
      );
      final Rect barRect = tester.getRect(timelineBar);
      await tester.dragFrom(
        Offset(barRect.left + barRect.width * 0.2, barRect.center.dy),
        Offset(barRect.width * 0.4, 0.0),
      );
      await tester.pumpAndSettle();

      expect(find.text(UiStrings.reanalyzeRangeButton), findsOneWidget);
      await tester.tap(find.text(UiStrings.reanalyzeRangeButton));
      await tester.pumpAndSettle();

      expect(requestedStart, isNotNull);
      expect(requestedEnd, isNotNull);
      expect(requestedEnd!, greaterThan(requestedStart!));
      expect(
        requestedStart!,
        closeTo(result.totalDurationSec * 0.2, result.totalDurationSec * 0.08),
      );
      expect(
        requestedEnd!,
        closeTo(result.totalDurationSec * 0.6, result.totalDurationSec * 0.08),
      );

      await tester.tap(find.text(UiStrings.resetFullTrackButton));
      await tester.pumpAndSettle();
      expect(resetCalled, isTrue);
    });

    testWidgets(
        'SignalChartsPanel allows dragging a time range directly on the waveform to re-analyze',
        (WidgetTester tester) async {
      final AudioBuffer demoBuffer = DemoMorseSynthesizer.createDemoBuffer();
      final AnalysisResult result = AnalysisPipeline.runSync(
        buffer: demoBuffer,
        config: const AnalysisConfig(),
      );
      final MorseBlockResult block = result.blockAt(0);

      double? requestedStart;
      double? requestedEnd;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: SizedBox(
                width: 720.0,
                child: SignalChartsPanel(
                  block: block,
                  playbackSnapshot: const PlaybackSnapshot(
                    activeTrack: PlaybackTrack.none,
                    isPlaying: false,
                    positionSeconds: 0.0,
                  ),
                  onPlaySurrounding: () {},
                  onPlayIsolated: () {},
                  onStopAudio: () {},
                  onExportIsolatedWav: () {},
                  onReanalyzeRange: (double start, double end) {
                    requestedStart = start;
                    requestedEnd = end;
                  },
                  onResetFullTrack: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final Finder waveformGesture = find.descendant(
        of: find.descendant(
          of: find.byType(SignalChartsPanel),
          matching: find.byType(ClipRRect),
        ),
        matching: find.byType(GestureDetector),
      ).first;
      final Rect rect = tester.getRect(waveformGesture);
      await tester.dragFrom(
        Offset(rect.left + rect.width * 0.25, rect.center.dy),
        Offset(rect.width * 0.35, 0.0),
      );
      await tester.pumpAndSettle();

      expect(find.text(UiStrings.reanalyzeRangeButton), findsOneWidget);
      await tester.tap(find.text(UiStrings.reanalyzeRangeButton));
      await tester.pumpAndSettle();

      expect(requestedStart, isNotNull);
      expect(requestedEnd, isNotNull);
      expect(requestedEnd!, greaterThan(requestedStart!));
      expect(requestedStart!, greaterThanOrEqualTo(block.plotData.windowStartSec));
      expect(requestedEnd!, lessThanOrEqualTo(block.plotData.windowEndSec));
    });

    testWidgets(
        'AppDisclaimerFooter displays hobby notice and gates GitHub link to web flag',
        (WidgetTester tester) async {
      bool opened = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme(),
          home: const Scaffold(
            body: AppDisclaimerFooter(showGithubLink: false),
          ),
        ),
      );
      expect(find.text(UiStrings.hobbyDisclaimerText), findsOneWidget);
      expect(find.text(UiStrings.githubLinkLabel), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme(),
          home: Scaffold(
            body: AppDisclaimerFooter(
              showGithubLink: true,
              onOpenGithub: () => opened = true,
            ),
          ),
        ),
      );
      expect(find.text(UiStrings.hobbyDisclaimerText), findsOneWidget);
      expect(find.text(UiStrings.githubLinkLabel), findsOneWidget);
      await tester.tap(find.text(UiStrings.githubLinkLabel));
      expect(opened, isTrue);
    });
  });
}

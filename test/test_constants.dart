/// Constants shared across unit, widget, and coding-standards tests.
abstract final class TestConstants {
  /// Synthetic audio generation defaults.
  static const int sampleRate = 16000;
  static const int highSampleRate = 44100;
  static const double carrierHz = 1000.0;
  static const double altCarrierHz = 1450.0;
  static const double stopbandHz = 2600.0;
  static const double toneAmplitude = 0.8;
  static const double noiseAmplitude = 0.25;
  static const double leadingSilenceSec = 0.8;
  static const double trailingSilenceSec = 0.8;
  static const double rampSeconds = 0.004;
  static const double dotUnitSlowSec = 0.1;
  static const double dotUnitFastSec = 0.048;
  static const double dotUnitStandardSec = 0.06;
  static const double carrierToleranceHz = 5.0;
  static const double wpmTolerance = 3.5;
  static const double timeToleranceSec = 0.06;
  static const double amplitudeTolerance = 0.08;
  static const double strictTolerance = 1e-4;
  static const double stopbandAttenuationRatio = 0.15;
  static const double passbandMinGain = 0.7;

  /// FFT and filter test sizes.
  static const int fftTestLength = 4096;
  static const int envelopeTrimSamples = 256;
  static const double envelopeFlatnessTolerance = 0.06;
  static const int syntheticSeed = 42;
  static const int wavTestFrames = 120;
  static const int stereoChannels = 2;
  static const double wavClipStartSec = 0.25;
  static const double wavClipDurationSec = 0.5;
  static const double pcm8Tolerance = 0.02;
  static const double pcm16Tolerance = 0.001;

  /// Morse test patterns and expected outputs.
  static const String testSourceLabel = 'synthetic_morse.wav';
  static const String patternSos = '... --- ...';
  static const String expectedSos = 'SOS';
  static const String patternHiThere = '.... .. / - .... . .-. .';
  static const String expectedHiThere = 'HI THERE';
  static const String patternWabunIroha = '.- .-.- -...';
  static const String expectedWabunIroha = 'イロハ';
  static const String patternWabunGakkou = '.-.. .. .--. ---- ..-';
  static const String expectedWabunGakkouComposed = 'ガツコウ';
  static const String patternWabunPanda = '-... ..--. .-.-. -. ..';
  static const String expectedWabunPandaComposed = 'パンダ';
  static const String patternWabunVu = '..- ..';
  static const String expectedWabunVuComposed = 'ヴ';
  static const String patternUnknown = '........';
  static const String fakeUrlValid = 'https://example.com/test_signal.wav';
  static const String fakeUrlInvalidScheme = 'ftp://example.com/test.wav';
  static const String fakeUnsupportedFilePath = '/tmp/audio.xyz';
  static const String spaceSeparator = ' ';
  static const String wordSlashSeparator = '/';
  static const double desktopViewportWidth = 1280.0;
  static const double desktopViewportHeight = 900.0;
  static const double mobileViewportWidth = 412.0;
  static const double mobileViewportHeight = 915.0;

  /// Coding standards test path and pattern constants.
  static const String libDirName = 'lib';
  static const String constantsDirSegment = 'constants';
  static const String dartExtension = '.dart';
  static const String morseTablesFileName = 'morse_tables.dart';
  static const String abbreviationDefaultsFileName =
      'abbreviation_defaults.dart';
  static const String uiStringsJaFileName = 'ui_strings_ja.dart';
  static const String readmeFileName = 'README.md';
  static const String cjkRegexPattern =
      r'[\u3040-\u309F\u30A0-\u30FF\u4E00-\u9FFF]';
  static const int maxFileLines = 500;
  static const int maxFunctionLines = 80;

  /// Pulse glitch test values.
  static const double glitchDurationSec = 0.004;
  static const double manualDashThresholdMs = 130.0;
  static const double manualCharGapMs = 100.0;
  static const double manualWordGapMs = 280.0;
  static const double manualContextMarginSec = 0.35;

  /// Phase 2 abbreviation, encoder, and mic auto-commit test constants.
  static const String abbrevSampleEnglish = 'TNX QTH TOKYO 73';
  static const String abbrevExpectedEnglishSub = 'thank you';
  static const String abbrevExpectedEnglish73 = 'best regards';
  static const String abbrevCompressEnglishInput =
      'Thank you very much, my location is Tokyo, best regards';
  static const String abbrevCompressEnglishExpectedCode = 'TNX';
  static const String abbrevSampleJapanese = 'オハ リヨ ドウゾ';
  static const String abbrevExpectedJapaneseSub = '了解';
  static const String abbrevCompressJapaneseInput = 'ありがとう よろしく';
  static const String abbrevCompressJapaneseExpected = 'アリ ヨロ';
  static const String customCode = 'ZTEST';
  static const String customExpansion = 'custom test phrase';
  static const String customUpdatedExpansion = 'updated custom phrase';
  static const String customAlias = 'test alias';
  static const String malformedJson = '{invalid json';
  static const String encoderInputEnglish = 'SOS';
  static const String encoderInputEnglishWords = 'CQ 73';
  static const String encoderExpectedEnglishWords = 'CQ 73';
  static const String encoderInputHiragana = 'がっこう';
  static const String encoderExpectedHiraganaDecoded = 'ガツコウ';
  static const String encoderInputPanda = 'ぱんだ';
  static const String encoderExpectedPandaDecoded = 'パンダ';
  static const String encoderInputArigatou = 'ありがとう';
  static const String encoderExpectedArigatouDecoded = 'アリガトウ';
  static const double encoderTestFreqHz = 950.0;
  static const double encoderTestWpm = 18.0;
  static const double micChunkDurationSec = 0.2;
  static const double micSilenceTimeoutSec = 1.0;
  static const String txSampleMessage = 'Thank you';
  static const String convReplyMessage = 'CQ';
}

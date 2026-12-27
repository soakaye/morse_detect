/// Audio file, WAV container, network, and external tool constants.
abstract final class AudioConstants {
  /// Supported audio file extensions without leading dot (Android & Web).
  static const List<String> supportedExtensions = <String>[
    'wav',
    'mp3',
    'm4a',
    'aac',
    'ogg',
    'flac',
    'webm',
    'opus',
  ];

  /// Natively supported audio extensions on Apple platforms (macOS / iOS).
  static const List<String> appleSupportedExtensions = <String>[
    'wav',
    'mp3',
    'm4a',
    'aac',
    'flac',
  ];

  /// Natively supported audio extensions on Windows (Media Foundation).
  static const List<String> windowsSupportedExtensions = <String>[
    'wav',
    'mp3',
    'm4a',
    'aac',
    'flac',
  ];

  /// Natively supported audio extensions on Linux without external decoders.
  static const List<String> linuxSupportedExtensions = <String>[
    'wav',
  ];

  /// WAV file extension without leading dot.
  static const String wavExtension = 'wav';

  /// JSON file extension without leading dot.
  static const String jsonExtension = 'json';

  /// Dot prefix for file extension matching.
  static const String extensionDot = '.';

  /// RIFF/WAV FourCC identifiers and header geometry.
  static const String riffChunkId = 'RIFF';
  static const String waveFormatId = 'WAVE';
  static const String fmtChunkId = 'fmt ';
  static const String dataChunkId = 'data';
  static const int wavHeaderSizeBytes = 44;
  static const int riffChunkSizeOffset = 4;
  static const int riffHeaderOverheadBytes = 36;
  static const int fmtChunkSizePcm = 16;
  static const int chunkHeaderSizeBytes = 8;
  static const int riffHeaderSizeBytes = 12;
  static const int audioFormatPcm = 1;
  static const int audioFormatIeeeFloat = 3;
  static const int audioFormatExtensible = 0xFFFE;
  static const int extensibleMinFmtSize = 40;
  static const int extensibleSubFormatOffset = 24;
  static const int monoChannelCount = 1;

  /// WAV field byte offsets within the fmt chunk payload.
  static const int fmtAudioFormatOffset = 0;
  static const int fmtNumChannelsOffset = 2;
  static const int fmtSampleRateOffset = 4;
  static const int fmtBitsPerSampleOffset = 14;

  /// WAV header write offsets.
  static const int wavOffsetWave = 8;
  static const int wavOffsetFmt = 12;
  static const int wavOffsetFmtSize = 16;
  static const int wavOffsetAudioFormat = 20;
  static const int wavOffsetNumChannels = 22;
  static const int wavOffsetSampleRate = 24;
  static const int wavOffsetByteRate = 28;
  static const int wavOffsetBlockAlign = 32;
  static const int wavOffsetBitsPerSample = 34;
  static const int wavOffsetDataId = 36;
  static const int wavOffsetDataSize = 40;

  /// PCM bit depths and normalization denominators.
  static const int bitsPerByte = 8;
  static const int pcm8BitDepth = 8;
  static const int pcm16BitDepth = 16;
  static const int pcm24BitDepth = 24;
  static const int pcm32BitDepth = 32;
  static const int bytesPerSample16 = 2;
  static const int bytesPerSample24 = 3;
  static const int bytesPerSample32 = 4;
  static const double pcm8ZeroOffset = 128.0;
  static const double pcm8Scale = 128.0;
  static const double pcm16Scale = 32768.0;
  static const int pcm16MaxPositive = 32767;
  static const int pcm16MinNegative = -32768;
  static const double pcm24Scale = 8388608.0;
  static const int pcm24SignBit = 0x800000;
  static const int pcm24SignExtend = 0x1000000;
  static const double pcm32Scale = 2147483648.0;

  /// URL validation and download safeguards.
  static const String httpGetMethod = 'GET';
  static const String httpScheme = 'http';
  static const String httpsScheme = 'https';
  static const int httpStatusOk = 200;
  static const int httpStatusPartialContent = 206;
  static const int httpRedirectMax = 399;
  static const int urlDownloadTimeoutSeconds = 60;
  static const int maxDownloadBytes = 100 * 1024 * 1024;
  static const String contentTypeHeader = 'content-type';
  static const String audioMimePrefix = 'audio/';
  static const String wavMimeType = 'audio/wav';
  static const String jsonMimeType = 'application/json';
  static const String wavMimeSubtype = 'wav';
  static const String xWavMimeSubtype = 'x-wav';
  static const String waveMimeSubtype = 'wave';

  /// YouTube host patterns recognized for media stream resolution.
  static const List<String> youtubeHostPatterns = <String>[
    'youtube.com',
    'youtu.be',
    'm.youtube.com',
    'music.youtube.com',
  ];

  /// Temporary workspace directory and artifact file names.
  static const String tempSessionPrefix = 'morse_detect_session_';
  static const String demoAssetDirectoryPrefix = 'assets/demo/';
  static const String downloadedAudioFilePrefix = 'downloaded_audio';
  static const String decodedMonoWavFileName = 'decoded_mono.wav';
  static const String surroundingClipFileName = 'morse_surrounding.wav';
  static const String isolatedAudioFileName = 'morse_extracted.wav';
  static const String transmitWavFileName = 'morse_transmit.wav';
  static const String exportJsonFileName = 'morse_analysis.json';
  static const String abbreviationsCustomFileName = 'abbreviations_custom.json';
  static const String abbreviationsExportFileName = 'abbreviations_export.json';
  static const String webStorageKeyAbbreviations =
      'morse_detect_abbreviations_v1';
  static const String webStorageKeyPrefix = 'morse_detect_storage_v1_';
  static const String pathSeparator = '/';
  static const String windowsSeparator = r'\';

  /// Localhost hostnames permitted over plain HTTP for local testing.
  static const List<String> localhostHosts = <String>[
    'localhost',
    '127.0.0.1',
    '::1',
  ];

  /// Default extension fallback when downloaded stream container name is empty.
  static const String defaultDownloadExtension = 'bin';

  /// Regex stripping unsafe characters from downloaded file extensions.
  static const String alphanumericSanitizePattern = r'[^a-zA-Z0-9]';

  /// Default synthetic sample rate for test audio generation.
  static const int defaultSampleRateHz = 44100;
}

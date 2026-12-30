import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../constants/app_constants.dart';
import '../constants/audio_constants.dart';
import '../constants/translation_constants.dart';
import '../constants/ui_strings.dart';
import '../models/audio_buffer.dart';

/// Web implementation of platform IO backed by browser Web Audio API and `localStorage`.
Future<T> runInBackgroundImpl<T>(T Function() computation) async {
  return computation();
}

/// True on web builds where the browser Web Audio API can decode compressed audio.
bool get supportsInMemoryAudioDecodeImpl => true;

/// Decodes compressed audio [bytes] into a mono [AudioBuffer] using Web Audio API.
Future<AudioBuffer> decodeAudioBytesInMemoryImpl({
  required Uint8List bytes,
  required String sourceLabel,
  double? clipStartSec,
  double? clipDurationSec,
}) async {
  final web.AudioContext context = web.AudioContext();
  try {
    // Copy to avoid detaching the caller's buffer or exposing slice offsets.
    final Uint8List byteCopy = Uint8List.fromList(bytes);
    final web.AudioBuffer decoded =
        await context.decodeAudioData(byteCopy.buffer.toJS).toDart;
    final int numChannels = decoded.numberOfChannels;
    final int totalFrames = decoded.length;
    final int sampleRateHz = decoded.sampleRate.round();

    if (numChannels <= 0 || sampleRateHz <= 0) {
      throw const FormatException(UiStrings.errorUnsupportedFormat);
    }

    final double effectiveStartSec =
        (clipStartSec != null && clipStartSec > 0.0) ? clipStartSec : 0.0;
    final int startFrame = math.min(
      totalFrames,
      (effectiveStartSec * sampleRateHz).floor(),
    );
    final int requestedEndFrame =
        (clipDurationSec != null && clipDurationSec > 0.0)
            ? startFrame + (clipDurationSec * sampleRateHz).round()
            : totalFrames;
    final int endFrame = math.min(totalFrames, requestedEndFrame);
    final int frameCount = math.max(0, endFrame - startFrame);

    final List<Float32List> channels = List<Float32List>.generate(
      numChannels,
      (int ch) => decoded.getChannelData(ch).toDart,
      growable: false,
    );

    final Float64List mono = Float64List(frameCount);
    for (int frameIndex = 0; frameIndex < frameCount; frameIndex++) {
      final int sourceIndex = startFrame + frameIndex;
      double channelSum = 0.0;
      for (int ch = 0; ch < numChannels; ch++) {
        channelSum += channels[ch][sourceIndex];
      }
      mono[frameIndex] = channelSum / numChannels;
    }

    return AudioBuffer(
      samples: mono,
      sampleRateHz: sampleRateHz,
      sourceLabel: sourceLabel,
      baseOffsetSeconds: startFrame / sampleRateHz,
    );
  } on FormatException {
    rethrow;
  } catch (error) {
    throw FormatException(
      '${UiStrings.errorWebAudioDecodeFailedPrefix}$error',
    );
  } finally {
    try {
      await context.close().toDart;
    } catch (_) {
      // Ignore close errors if the browser already closed the context.
    }
  }
}

/// Throws on web because arbitrary local paths cannot be read directly.
Future<Uint8List> readFileBytesImpl(String filePath) async {
  throw const FormatException(UiStrings.errorFilePathUnavailableOnWeb);
}

/// Throws on web because temporary disk files are not used in browser memory.
Future<String> writeTempFileImpl({
  required Uint8List bytes,
  required String fileName,
}) async {
  throw const FormatException(UiStrings.errorWebRequiresWav);
}

/// Throws on web because native codec file output is unavailable.
Future<String> allocateTempWavPathImpl() async {
  throw const FormatException(UiStrings.errorWebRequiresWav);
}

/// Returns empty paths on web since playback uses in-memory `BytesSource`.
Future<({String? surroundingPath, String? isolatedPath})> persistWavClipsImpl({
  required Uint8List surroundingWavBytes,
  required Uint8List isolatedWavBytes,
}) async {
  return (surroundingPath: null, isolatedPath: null);
}

/// Returns full browser-decodable audio extensions on web builds.
List<String> get supportedAudioExtensionsImpl =>
    AudioConstants.supportedExtensions;

/// No-op on web builds without a local filesystem.
Future<void> cleanupTempSessionsImpl() async {}

/// No-op on web builds without a local filesystem.
Future<void> deleteTempFileParentImpl(String filePath) async {}

/// Unsupported in browser builds due to CORS and streaming constraints.
Future<String> downloadYoutubeAudioToTempFileImpl(String url) async {
  throw const FormatException(UiStrings.errorWebYoutubeUnsupported);
}

final Map<String, String> _webAppDataFallback = <String, String>{};

String _storageKeyForFile(String fileName) {
  if (fileName == AudioConstants.abbreviationsCustomFileName) {
    return AudioConstants.webStorageKeyAbbreviations;
  }
  if (fileName == TranslationConstants.settingsFileName) {
    return TranslationConstants.webStorageKeySettings;
  }
  return '${AudioConstants.webStorageKeyPrefix}$fileName';
}

/// Reads persisted text from browser `localStorage`, falling back to memory.
Future<String?> readAppDataTextImpl(String fileName) async {
  final String key = _storageKeyForFile(fileName);
  try {
    return web.window.localStorage.getItem(key) ?? _webAppDataFallback[key];
  } catch (_) {
    return _webAppDataFallback[key];
  }
}

/// Writes text to browser `localStorage`, falling back to memory if blocked.
Future<void> writeAppDataTextImpl(String fileName, String content) async {
  final String key = _storageKeyForFile(fileName);
  _webAppDataFallback[key] = content;
  try {
    web.window.localStorage.setItem(key, content);
  } catch (_) {
    // Keep the in-memory copy when storage is unavailable or quota-limited.
  }
}

/// Opens an external HTTPS [url] in a new browser tab safely.
void openExternalUrlImpl(String url) {
  web.window.open(
    url,
    AppConstants.externalLinkTargetBlank,
    AppConstants.externalLinkFeatures,
  );
}

import 'dart:typed_data';

import '../constants/audio_constants.dart';
import '../constants/ui_strings.dart';
import '../models/audio_buffer.dart';

/// Fallback implementation of platform IO operations for unsupported runtimes.
Future<T> runInBackgroundImpl<T>(T Function() computation) async {
  return computation();
}

/// False on fallback runtimes without the Web Audio API.
bool get supportsInMemoryAudioDecodeImpl => false;

/// Unsupported on fallback runtimes without the Web Audio API.
Future<AudioBuffer> decodeAudioBytesInMemoryImpl({
  required Uint8List bytes,
  required String sourceLabel,
  double? clipStartSec,
  double? clipDurationSec,
}) async {
  throw const FormatException(UiStrings.errorWebRequiresWav);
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

/// Returns empty paths on web since playback uses in-memory [BytesSource].
Future<({String? surroundingPath, String? isolatedPath})> persistWavClipsImpl({
  required Uint8List surroundingWavBytes,
  required Uint8List isolatedWavBytes,
}) async {
  return (surroundingPath: null, isolatedPath: null);
}

/// Returns full web-compatible extension list on fallback runtimes.
List<String> get supportedAudioExtensionsImpl =>
    AudioConstants.supportedExtensions;

/// No-op on fallback runtimes without a local filesystem.
Future<void> cleanupTempSessionsImpl() async {}

/// No-op on fallback runtimes without a local filesystem.
Future<void> deleteTempFileParentImpl(String filePath) async {}

/// Unsupported in browser preview due to CORS and filesystem constraints.
Future<String> downloadYoutubeAudioToTempFileImpl(String url) async {
  throw const FormatException(UiStrings.errorWebYoutubeUnsupported);
}

final Map<String, String> _webAppDataStore = <String, String>{};

/// Reads persisted text from the in-memory store on web fallback builds.
Future<String?> readAppDataTextImpl(String fileName) async {
  return _webAppDataStore[fileName];
}

/// Writes text to the in-memory store on web fallback builds.
Future<void> writeAppDataTextImpl(String fileName, String content) async {
  _webAppDataStore[fileName] = content;
}

/// No-op on fallback runtimes without a browser window.
void openExternalUrlImpl(String url) {}

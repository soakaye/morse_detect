import 'dart:typed_data';

import '../models/audio_buffer.dart';
import 'platform_io_stub.dart'
    if (dart.library.io) 'platform_io_native.dart'
    if (dart.library.js_interop) 'platform_io_web.dart' as impl;

/// Platform-neutral abstraction over native filesystem, Isolate, and process IO.
abstract final class PlatformIo {
  /// Runs [computation] on a background Isolate on native platforms, or
  /// asynchronously on the main event loop on web builds.
  static Future<T> runInBackground<T>(T Function() computation) =>
      impl.runInBackgroundImpl<T>(computation);

  /// Returns true when compressed audio bytes can be decoded directly in memory
  /// (e.g., via the browser Web Audio API).
  static bool get supportsInMemoryAudioDecode =>
      impl.supportsInMemoryAudioDecodeImpl;

  /// Decodes compressed audio [bytes] into a mono [AudioBuffer] in memory on
  /// platforms where [supportsInMemoryAudioDecode] is true.
  static Future<AudioBuffer> decodeAudioBytesInMemory({
    required Uint8List bytes,
    required String sourceLabel,
    double? clipStartSec,
    double? clipDurationSec,
  }) =>
      impl.decodeAudioBytesInMemoryImpl(
        bytes: bytes,
        sourceLabel: sourceLabel,
        clipStartSec: clipStartSec,
        clipDurationSec: clipDurationSec,
      );

  /// Reads raw bytes from a local filesystem [filePath] (native platforms only).
  static Future<Uint8List> readFileBytes(String filePath) =>
      impl.readFileBytesImpl(filePath);

  /// Writes [bytes] into a freshly created temporary session file named [fileName]
  /// and returns its absolute path (native platforms only).
  static Future<String> writeTempFile({
    required Uint8List bytes,
    required String fileName,
  }) =>
      impl.writeTempFileImpl(bytes: bytes, fileName: fileName);

  /// Creates a temporary WAV file path for native audio decoding output.
  static Future<String> allocateTempWavPath() => impl.allocateTempWavPathImpl();

  /// Persists surrounding and isolated WAV clips to temporary files on native
  /// platforms; returns `(null, null)` on web builds.
  static Future<({String? surroundingPath, String? isolatedPath})>
      persistWavClips({
    required Uint8List surroundingWavBytes,
    required Uint8List isolatedWavBytes,
  }) =>
          impl.persistWavClipsImpl(
            surroundingWavBytes: surroundingWavBytes,
            isolatedWavBytes: isolatedWavBytes,
          );

  /// Returns natively supported audio file extensions for the current platform.
  static List<String> get supportedAudioExtensions =>
      impl.supportedAudioExtensionsImpl;

  /// Removes stale temporary session directories left by previous runs.
  static Future<void> cleanupTempSessions() => impl.cleanupTempSessionsImpl();

  /// Deletes the temporary session directory containing [filePath] when it
  /// matches [AudioConstants.tempSessionPrefix].
  static Future<void> deleteTempFileParent(String filePath) =>
      impl.deleteTempFileParentImpl(filePath);

  /// Downloads the best audio-only stream for a YouTube URL to a temporary file.
  static Future<String> downloadYoutubeAudioToTempFile(String url) =>
      impl.downloadYoutubeAudioToTempFileImpl(url);

  /// Reads UTF-8 text from persistent app-data storage, or returns null.
  static Future<String?> readAppDataText(String fileName) =>
      impl.readAppDataTextImpl(fileName);

  /// Writes UTF-8 [content] to persistent app-data storage under [fileName].
  static Future<void> writeAppDataText(String fileName, String content) =>
      impl.writeAppDataTextImpl(fileName, content);

  /// Opens an external URL in a new tab on web builds (no-op on native).
  static void openExternalUrl(String url) => impl.openExternalUrlImpl(url);
}

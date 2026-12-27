import 'dart:typed_data';

import 'platform_io_stub.dart' if (dart.library.io) 'platform_io_native.dart'
    as impl;

/// Platform-neutral abstraction over native filesystem, Isolate, and process IO.
abstract final class PlatformIo {
  /// Runs [computation] on a background Isolate on native platforms, or
  /// asynchronously on the main event loop on web preview builds.
  static Future<T> runInBackground<T>(T Function() computation) =>
      impl.runInBackgroundImpl<T>(computation);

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
  /// platforms; returns `(null, null)` on web preview builds.
  static Future<({String? surroundingPath, String? isolatedPath})>
      persistWavClips({
    required Uint8List surroundingWavBytes,
    required Uint8List isolatedWavBytes,
  }) =>
          impl.persistWavClipsImpl(
            surroundingWavBytes: surroundingWavBytes,
            isolatedWavBytes: isolatedWavBytes,
          );

  /// Returns true when running on Linux desktop.
  static bool get isLinuxDesktop => impl.isLinuxDesktopImpl;

  /// Runs FFmpeg CLI on Linux desktop to convert compressed audio to mono WAV.
  static Future<void> runLinuxFfmpegDecode({
    required String inputPath,
    required String outputPath,
    double? startSec,
    double? durationSec,
  }) =>
      impl.runLinuxFfmpegDecodeImpl(
        inputPath: inputPath,
        outputPath: outputPath,
        startSec: startSec,
        durationSec: durationSec,
      );

  /// Downloads the best audio-only stream for a YouTube URL to a temporary file.
  static Future<String> downloadYoutubeAudioToTempFile(String url) =>
      impl.downloadYoutubeAudioToTempFileImpl(url);

  /// Reads UTF-8 text from persistent app-data storage, or returns null.
  static Future<String?> readAppDataText(String fileName) =>
      impl.readAppDataTextImpl(fileName);

  /// Writes UTF-8 [content] to persistent app-data storage under [fileName].
  static Future<void> writeAppDataText(String fileName, String content) =>
      impl.writeAppDataTextImpl(fileName, content);
}

import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../constants/audio_constants.dart';
import '../constants/ui_strings.dart';
import '../models/audio_buffer.dart';

/// Native implementation of platform IO backed by `dart:io` and `dart:isolate`.
Future<T> runInBackgroundImpl<T>(T Function() computation) {
  return Isolate.run<T>(computation);
}

/// False on native platforms; compressed decoding uses OS native codecs or FFmpeg.
bool get supportsInMemoryAudioDecodeImpl => false;

/// Unsupported on native platforms where temp-file OS codecs handle decoding.
Future<AudioBuffer> decodeAudioBytesInMemoryImpl({
  required Uint8List bytes,
  required String sourceLabel,
  double? clipStartSec,
  double? clipDurationSec,
}) async {
  throw const FormatException(UiStrings.errorUnsupportedFormat);
}

/// Reads bytes from a local filesystem path.
Future<Uint8List> readFileBytesImpl(String filePath) {
  return File(filePath).readAsBytes();
}

Future<Directory> _createTempSessionDir() async {
  final Directory baseTemp = await getTemporaryDirectory();
  await baseTemp.create(recursive: true);
  return baseTemp.createTemp(AudioConstants.tempSessionPrefix);
}

/// Writes [bytes] into a new temporary session directory under [fileName].
Future<String> writeTempFileImpl({
  required Uint8List bytes,
  required String fileName,
}) async {
  final Directory sessionDir = await _createTempSessionDir();
  final String filePath = p.join(sessionDir.path, fileName);
  await File(filePath).writeAsBytes(bytes, flush: true);
  return filePath;
}

/// Allocates a temporary mono WAV file path inside a session directory.
Future<String> allocateTempWavPathImpl() async {
  final Directory sessionDir = await _createTempSessionDir();
  return p.join(sessionDir.path, AudioConstants.decodedMonoWavFileName);
}

/// Writes surrounding and isolated WAV clips to temporary files for native playback.
Future<({String? surroundingPath, String? isolatedPath})> persistWavClipsImpl({
  required Uint8List surroundingWavBytes,
  required Uint8List isolatedWavBytes,
}) async {
  final Directory sessionDir = await _createTempSessionDir();
  final String surroundingPath = p.join(
    sessionDir.path,
    AudioConstants.surroundingClipFileName,
  );
  final String isolatedPath = p.join(
    sessionDir.path,
    AudioConstants.isolatedAudioFileName,
  );
  await File(surroundingPath).writeAsBytes(surroundingWavBytes, flush: true);
  await File(isolatedPath).writeAsBytes(isolatedWavBytes, flush: true);
  return (surroundingPath: surroundingPath, isolatedPath: isolatedPath);
}

/// Returns natively supported audio file extensions for the current OS.
List<String> get supportedAudioExtensionsImpl {
  if (Platform.isMacOS || Platform.isIOS) {
    return AudioConstants.appleSupportedExtensions;
  }
  if (Platform.isWindows) {
    return AudioConstants.windowsSupportedExtensions;
  }
  if (Platform.isLinux) {
    return AudioConstants.linuxSupportedExtensions;
  }
  return AudioConstants.supportedExtensions;
}

/// Deletes stale temporary session directories created by previous runs.
Future<void> cleanupTempSessionsImpl() async {
  try {
    final Directory baseTemp = await getTemporaryDirectory();
    if (!await baseTemp.exists()) {
      return;
    }
    await for (final FileSystemEntity entity in baseTemp.list()) {
      if (entity is! Directory) {
        continue;
      }
      if (p.basename(entity.path).startsWith(AudioConstants.tempSessionPrefix)) {
        try {
          await entity.delete(recursive: true);
        } catch (_) {
          // Ignore locked or already-removed temp session directories.
        }
      }
    }
  } catch (_) {
    // Ignore errors when temp storage is unavailable.
  }
}

/// Deletes the parent session directory of [filePath] if it starts with
/// [AudioConstants.tempSessionPrefix].
Future<void> deleteTempFileParentImpl(String filePath) async {
  try {
    final String parentPath = p.dirname(filePath);
    if (!p.basename(parentPath).startsWith(AudioConstants.tempSessionPrefix)) {
      return;
    }
    final Directory parentDir = Directory(parentPath);
    if (await parentDir.exists()) {
      await parentDir.delete(recursive: true);
    }
  } catch (_) {
    // Ignore cleanup errors for temporary files.
  }
}

/// Downloads the best natively compatible audio-only stream from a YouTube URL.
Future<String> downloadYoutubeAudioToTempFileImpl(String url) async {
  final YoutubeExplode yt = YoutubeExplode();
  Directory? workDir;
  try {
    final StreamManifest manifest =
        await yt.videos.streamsClient.getManifest(url);
    final Iterable<AudioOnlyStreamInfo> streams = manifest.audioOnly;
    if (streams.isEmpty) {
      throw const FormatException(UiStrings.errorYoutubeNoAudioStream);
    }

    final bool preferMp4 =
        Platform.isMacOS || Platform.isIOS || Platform.isWindows;
    final Iterable<AudioOnlyStreamInfo> mp4Streams = preferMp4
        ? streams.where(
            (AudioOnlyStreamInfo s) => s.container == StreamContainer.mp4,
          )
        : const Iterable<AudioOnlyStreamInfo>.empty();
    final Iterable<AudioOnlyStreamInfo> candidates =
        mp4Streams.isNotEmpty ? mp4Streams : streams;
    final AudioOnlyStreamInfo bestStream = candidates.withHighestBitrate();

    workDir = await _createTempSessionDir();
    final String rawExt = bestStream.container.name.replaceAll(
      RegExp(AudioConstants.alphanumericSanitizePattern),
      '',
    );
    final String ext =
        rawExt.isEmpty ? AudioConstants.defaultDownloadExtension : rawExt;
    final String rawPath = p.join(
      workDir.path,
      '${AudioConstants.downloadedAudioFilePrefix}${AudioConstants.extensionDot}$ext',
    );
    final File outFile = File(rawPath);
    final IOSink sink = outFile.openWrite();
    int totalBytes = 0;
    try {
      await for (final List<int> chunk
          in yt.videos.streamsClient.get(bestStream)) {
        totalBytes += chunk.length;
        if (totalBytes > AudioConstants.maxDownloadBytes) {
          throw const FormatException(UiStrings.errorDownloadTooLarge);
        }
        sink.add(chunk);
      }
    } finally {
      await sink.flush();
      await sink.close();
    }
    return rawPath;
  } catch (_) {
    if (workDir != null) {
      try {
        if (await workDir.exists()) {
          await workDir.delete(recursive: true);
        }
      } catch (_) {
        // Ignore cleanup failure on error path.
      }
    }
    rethrow;
  } finally {
    yt.close();
  }
}

/// Reads UTF-8 text from the application documents directory, or returns null.
Future<String?> readAppDataTextImpl(String fileName) async {
  final Directory docsDir = await getApplicationDocumentsDirectory();
  final File file = File(p.join(docsDir.path, fileName));
  if (!await file.exists()) {
    return null;
  }
  return file.readAsString();
}

/// Writes UTF-8 [content] into the application documents directory.
Future<void> writeAppDataTextImpl(String fileName, String content) async {
  final Directory docsDir = await getApplicationDocumentsDirectory();
  if (!await docsDir.exists()) {
    await docsDir.create(recursive: true);
  }
  final File file = File(p.join(docsDir.path, fileName));
  await file.writeAsString(content, flush: true);
}

/// No-op on native builds (GitHub link footer is shown on web builds only).
void openExternalUrlImpl(String url) {}

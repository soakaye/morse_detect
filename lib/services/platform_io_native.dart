import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../constants/audio_constants.dart';
import '../constants/math_constants.dart';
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

/// Writes [bytes] into a new temporary session directory under [fileName].
Future<String> writeTempFileImpl({
  required Uint8List bytes,
  required String fileName,
}) async {
  final Directory baseTemp = await getTemporaryDirectory();
  final Directory sessionDir =
      await baseTemp.createTemp(AudioConstants.tempSessionPrefix);
  final String filePath =
      '${sessionDir.path}${AudioConstants.pathSeparator}$fileName';
  await File(filePath).writeAsBytes(bytes, flush: true);
  return filePath;
}

/// Allocates a temporary mono WAV file path inside a session directory.
Future<String> allocateTempWavPathImpl() async {
  final Directory baseTemp = await getTemporaryDirectory();
  final Directory sessionDir =
      await baseTemp.createTemp(AudioConstants.tempSessionPrefix);
  return '${sessionDir.path}${AudioConstants.pathSeparator}${AudioConstants.decodedMonoWavFileName}';
}

/// Writes surrounding and isolated WAV clips to temporary files for native playback.
Future<({String? surroundingPath, String? isolatedPath})> persistWavClipsImpl({
  required Uint8List surroundingWavBytes,
  required Uint8List isolatedWavBytes,
}) async {
  final Directory baseTemp = await getTemporaryDirectory();
  final Directory sessionDir =
      await baseTemp.createTemp(AudioConstants.tempSessionPrefix);
  final String surroundingPath =
      '${sessionDir.path}${AudioConstants.pathSeparator}${AudioConstants.surroundingClipFileName}';
  final String isolatedPath =
      '${sessionDir.path}${AudioConstants.pathSeparator}${AudioConstants.isolatedAudioFileName}';
  await File(surroundingPath).writeAsBytes(surroundingWavBytes, flush: true);
  await File(isolatedPath).writeAsBytes(isolatedWavBytes, flush: true);
  return (surroundingPath: surroundingPath, isolatedPath: isolatedPath);
}

/// Returns true when running on Linux desktop.
bool get isLinuxDesktopImpl => Platform.isLinux;

/// Invokes FFmpeg CLI on Linux desktop to decode compressed audio to mono WAV.
Future<void> runLinuxFfmpegDecodeImpl({
  required String inputPath,
  required String outputPath,
  double? startSec,
  double? durationSec,
}) async {
  final List<String> arguments = <String>[
    AudioConstants.ffmpegOverwriteFlag,
    AudioConstants.ffmpegInputFlag,
    inputPath,
  ];
  if (startSec != null && startSec > 0.0) {
    arguments.add(AudioConstants.ffmpegStartFlag);
    arguments.add(startSec.toStringAsFixed(MathConstants.decimalsThree));
  }
  if (durationSec != null && durationSec > 0.0) {
    arguments.add(AudioConstants.ffmpegDurationFlag);
    arguments.add(durationSec.toStringAsFixed(MathConstants.decimalsThree));
  }
  arguments.addAll(<String>[
    AudioConstants.ffmpegChannelsFlag,
    AudioConstants.ffmpegMonoChannelArg,
    AudioConstants.ffmpegAudioCodecFlag,
    AudioConstants.ffmpegPcm16Codec,
    outputPath,
  ]);

  try {
    final ProcessResult result = await Process.run(
      AudioConstants.ffmpegExecutable,
      arguments,
    );
    if (result.exitCode != AudioConstants.processSuccessExitCode) {
      final String stderrText = result.stderr.toString().trim();
      throw FormatException(
        '${UiStrings.errorNativeDecodeFailedPrefix}$stderrText',
      );
    }
  } on ProcessException {
    throw const FormatException(UiStrings.errorFfmpegNotFound);
  }
}

/// Downloads the highest-bitrate audio-only stream from a YouTube URL to disk.
Future<String> downloadYoutubeAudioToTempFileImpl(String url) async {
  final YoutubeExplode yt = YoutubeExplode();
  try {
    final StreamManifest manifest =
        await yt.videos.streamsClient.getManifest(url);
    final Iterable<AudioOnlyStreamInfo> streams = manifest.audioOnly;
    if (streams.isEmpty) {
      throw const FormatException(UiStrings.errorYoutubeNoAudioStream);
    }

    final AudioOnlyStreamInfo bestStream = streams.withHighestBitrate();
    final Directory baseTemp = await getTemporaryDirectory();
    final Directory workDir =
        await baseTemp.createTemp(AudioConstants.tempSessionPrefix);
    final String ext = bestStream.container.name;
    final String rawPath =
        '${workDir.path}${AudioConstants.pathSeparator}${AudioConstants.downloadedAudioFilePrefix}${AudioConstants.extensionDot}$ext';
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
  } finally {
    yt.close();
  }
}

/// Reads UTF-8 text from the application documents directory, or returns null.
Future<String?> readAppDataTextImpl(String fileName) async {
  final Directory docsDir = await getApplicationDocumentsDirectory();
  final File file = File(
    '${docsDir.path}${AudioConstants.pathSeparator}$fileName',
  );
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
  final File file = File(
    '${docsDir.path}${AudioConstants.pathSeparator}$fileName',
  );
  await file.writeAsString(content, flush: true);
}

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../../constants/audio_constants.dart';
import '../../constants/math_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/audio_buffer.dart';
import 'platform_audio_decoder.dart';
import 'wav_codec.dart';

/// Loads and normalizes audio from local files, direct HTTP URLs, and media URLs.
class AudioLoader {
  /// Creates an [AudioLoader] with optional injectable dependencies for testing.
  AudioLoader({
    http.Client? httpClient,
    NativeAudioDecoder? nativeDecoder,
    Future<Directory> Function()? tempDirProvider,
  })  : _httpClient = httpClient ?? http.Client(),
        _nativeDecoder = nativeDecoder ?? PlatformAudioDecoder(),
        _tempDirProvider = tempDirProvider ?? getTemporaryDirectory;

  final http.Client _httpClient;
  final NativeAudioDecoder _nativeDecoder;
  final Future<Directory> Function() _tempDirProvider;

  /// Loads a local audio file from [filePath] into a mono [AudioBuffer].
  Future<AudioBuffer> loadFromFile({
    required String filePath,
    double? clipStartSec,
    double? clipDurationSec,
  }) async {
    final String trimmedPath = filePath.trim();
    if (trimmedPath.isEmpty) {
      throw const FormatException(UiStrings.errorEmptyFilePath);
    }

    final File file = File(trimmedPath);
    final String label = _extractFileName(trimmedPath);
    final String extension = _extractExtension(trimmedPath);
    if (extension.isNotEmpty &&
        !AudioConstants.supportedExtensions.contains(extension)) {
      throw const FormatException(UiStrings.errorUnsupportedFormat);
    }

    final Uint8List rawBytes = await file.readAsBytes();
    if (WavCodec.isWavBytes(rawBytes)) {
      return WavCodec.decodeBytes(
        rawBytes,
        sourceLabel: label,
        clipStartSec: clipStartSec,
        clipDurationSec: clipDurationSec,
      );
    }

    return _decodeCompressedFileToBuffer(
      inputPath: trimmedPath,
      sourceLabel: label,
      clipStartSec: clipStartSec,
      clipDurationSec: clipDurationSec,
    );
  }

  /// Loads audio from a direct HTTP/HTTPS audio URL or a YouTube media URL.
  Future<AudioBuffer> loadFromUrl({
    required String url,
    double? clipStartSec,
    double? clipDurationSec,
  }) async {
    final String trimmedUrl = url.trim();
    if (trimmedUrl.isEmpty) {
      throw const FormatException(UiStrings.errorEmptyUrl);
    }

    final Uri? parsedUri = Uri.tryParse(trimmedUrl);
    if (parsedUri == null ||
        (parsedUri.scheme != AudioConstants.httpScheme &&
            parsedUri.scheme != AudioConstants.httpsScheme)) {
      throw const FormatException(UiStrings.errorInvalidUrlScheme);
    }

    if (_isYoutubeUrl(parsedUri)) {
      return _loadYoutubeAudio(
        url: trimmedUrl,
        clipStartSec: clipStartSec,
        clipDurationSec: clipDurationSec,
      );
    }

    return _loadDirectAudioUrl(
      uri: parsedUri,
      clipStartSec: clipStartSec,
      clipDurationSec: clipDurationSec,
    );
  }

  Future<AudioBuffer> _loadDirectAudioUrl({
    required Uri uri,
    double? clipStartSec,
    double? clipDurationSec,
  }) async {
    final http.Request request = http.Request(
      AudioConstants.httpGetMethod,
      uri,
    );
    final http.StreamedResponse response = await _httpClient.send(request).timeout(
          const Duration(seconds: AudioConstants.urlDownloadTimeoutSeconds),
        );

    if (response.statusCode < AudioConstants.httpStatusOk ||
        response.statusCode > AudioConstants.httpRedirectMax) {
      throw HttpException(
        '${UiStrings.errorDownloadFailedPrefix}${response.statusCode}',
        uri: uri,
      );
    }

    final BytesBuilder builder = BytesBuilder(copy: false);
    int totalBytes = 0;
    await for (final List<int> chunk in response.stream) {
      totalBytes += chunk.length;
      if (totalBytes > AudioConstants.maxDownloadBytes) {
        throw const FormatException(UiStrings.errorDownloadTooLarge);
      }
      builder.add(chunk);
    }

    final Uint8List bytes = builder.takeBytes();
    final String label = uri.toString();
    if (WavCodec.isWavBytes(bytes)) {
      return WavCodec.decodeBytes(
        bytes,
        sourceLabel: label,
        clipStartSec: clipStartSec,
        clipDurationSec: clipDurationSec,
      );
    }

    final Directory workDir = await _createTempSessionDir();
    final String inferredExt = _inferExtensionFromUriOrHeaders(
      uri,
      response.headers[AudioConstants.contentTypeHeader],
    );
    final String suffix = inferredExt.isEmpty
        ? ''
        : '${AudioConstants.extensionDot}$inferredExt';
    final String rawPath =
        '${workDir.path}${AudioConstants.pathSeparator}${AudioConstants.downloadedAudioFilePrefix}$suffix';
    await File(rawPath).writeAsBytes(bytes, flush: true);

    return _decodeCompressedFileToBuffer(
      inputPath: rawPath,
      sourceLabel: label,
      clipStartSec: clipStartSec,
      clipDurationSec: clipDurationSec,
    );
  }

  Future<AudioBuffer> _loadYoutubeAudio({
    required String url,
    double? clipStartSec,
    double? clipDurationSec,
  }) async {
    final YoutubeExplode yt = YoutubeExplode();
    try {
      final StreamManifest manifest =
          await yt.videos.streamsClient.getManifest(url);
      final Iterable<AudioOnlyStreamInfo> streams = manifest.audioOnly;
      if (streams.isEmpty) {
        throw const FormatException(UiStrings.errorYoutubeNoAudioStream);
      }

      final AudioOnlyStreamInfo bestStream = streams.withHighestBitrate();
      final Directory workDir = await _createTempSessionDir();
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

      return await _decodeCompressedFileToBuffer(
        inputPath: rawPath,
        sourceLabel: url,
        clipStartSec: clipStartSec,
        clipDurationSec: clipDurationSec,
      );
    } finally {
      yt.close();
    }
  }

  Future<AudioBuffer> _decodeCompressedFileToBuffer({
    required String inputPath,
    required String sourceLabel,
    double? clipStartSec,
    double? clipDurationSec,
  }) async {
    final Directory workDir = await _createTempSessionDir();
    final String decodedPath =
        '${workDir.path}${AudioConstants.pathSeparator}${AudioConstants.decodedMonoWavFileName}';
    await _nativeDecoder.decodeToWav(
      inputPath: inputPath,
      outputPath: decodedPath,
      startSec: clipStartSec,
      durationSec: clipDurationSec,
    );
    final Uint8List wavBytes = await File(decodedPath).readAsBytes();
    final AudioBuffer decoded = WavCodec.decodeBytes(
      wavBytes,
      sourceLabel: sourceLabel,
    );
    final double offsetSec =
        (clipStartSec != null && clipStartSec > 0.0) ? clipStartSec : 0.0;
    return AudioBuffer(
      samples: decoded.samples,
      sampleRateHz: decoded.sampleRateHz,
      sourceLabel: sourceLabel,
      baseOffsetSeconds: offsetSec,
    );
  }

  Future<Directory> _createTempSessionDir() async {
    final Directory baseDir = await _tempDirProvider();
    return baseDir.createTemp(AudioConstants.tempSessionPrefix);
  }

  bool _isYoutubeUrl(Uri uri) {
    final String host = uri.host.toLowerCase();
    for (final String pattern in AudioConstants.youtubeHostPatterns) {
      if (host == pattern ||
          host.endsWith('${AudioConstants.extensionDot}$pattern')) {
        return true;
      }
    }
    return false;
  }

  String _extractFileName(String path) {
    final int slashIdx = path.lastIndexOf(AudioConstants.pathSeparator);
    final int backslashIdx = path.lastIndexOf(AudioConstants.windowsSeparator);
    final int splitIdx =
        slashIdx > backslashIdx ? slashIdx : backslashIdx;
    if (splitIdx < 0) {
      return path;
    }
    return path.substring(splitIdx + MathConstants.intOne);
  }

  String _extractExtension(String path) {
    final String name = _extractFileName(path);
    final int dotIdx = name.lastIndexOf(AudioConstants.extensionDot);
    if (dotIdx < 0 || dotIdx == name.length - MathConstants.intOne) {
      return '';
    }
    return name.substring(dotIdx + MathConstants.intOne).toLowerCase();
  }

  String _inferExtensionFromUriOrHeaders(Uri uri, String? contentType) {
    final String uriExt = _extractExtension(uri.path);
    if (AudioConstants.supportedExtensions.contains(uriExt)) {
      return uriExt;
    }
    if (contentType != null) {
      final String lower = contentType.toLowerCase();
      if (lower.contains(AudioConstants.wavMimeSubtype) ||
          lower.contains(AudioConstants.xWavMimeSubtype) ||
          lower.contains(AudioConstants.waveMimeSubtype)) {
        return AudioConstants.wavExtension;
      }
      for (final String ext in AudioConstants.supportedExtensions) {
        if (lower.contains(ext)) {
          return ext;
        }
      }
    }
    return '';
  }

  /// Releases HTTP resources owned by this loader.
  void dispose() {
    _httpClient.close();
  }
}

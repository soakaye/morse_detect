import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../../constants/audio_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/audio_buffer.dart';
import '../platform_io.dart';
import 'platform_audio_decoder.dart';
import 'wav_codec.dart';

/// Function signature for decoding compressed audio bytes directly in memory.
typedef InMemoryAudioDecoder = Future<AudioBuffer> Function({
  required Uint8List bytes,
  required String sourceLabel,
  double? clipStartSec,
  double? clipDurationSec,
});

/// Loads and normalizes audio from local files, in-memory bytes, direct HTTP
/// URLs, and media URLs across native and web platforms.
class AudioLoader {
  /// Creates an [AudioLoader] with optional injectable dependencies for testing.
  AudioLoader({
    http.Client? httpClient,
    NativeAudioDecoder? nativeDecoder,
    InMemoryAudioDecoder? inMemoryDecoder,
  })  : _httpClient = httpClient ?? http.Client(),
        _nativeDecoder = nativeDecoder ?? PlatformAudioDecoder(),
        _inMemoryDecoder = inMemoryDecoder ??
            (PlatformIo.supportsInMemoryAudioDecode
                ? PlatformIo.decodeAudioBytesInMemory
                : null);

  final http.Client _httpClient;
  final NativeAudioDecoder _nativeDecoder;
  final InMemoryAudioDecoder? _inMemoryDecoder;

  /// Loads raw audio [bytes] (e.g., from web file picker or memory buffer).
  Future<AudioBuffer> loadFromBytes({
    required Uint8List bytes,
    required String sourceLabel,
    double? clipStartSec,
    double? clipDurationSec,
  }) async {
    if (bytes.isEmpty) {
      throw const FormatException(UiStrings.errorEmptyFilePath);
    }

    if (WavCodec.isWavBytes(bytes)) {
      return WavCodec.decodeBytes(
        bytes,
        sourceLabel: sourceLabel,
        clipStartSec: clipStartSec,
        clipDurationSec: clipDurationSec,
      );
    }

    final String extension = _extractExtension(sourceLabel);
    if (extension.isNotEmpty &&
        !PlatformIo.supportedAudioExtensions.contains(extension)) {
      throw const FormatException(UiStrings.errorUnsupportedFormat);
    }

    final InMemoryAudioDecoder? inMemoryDecoder = _inMemoryDecoder;
    if (inMemoryDecoder != null) {
      return inMemoryDecoder(
        bytes: bytes,
        sourceLabel: sourceLabel,
        clipStartSec: clipStartSec,
        clipDurationSec: clipDurationSec,
      );
    }

    final String suffix = extension.isEmpty
        ? ''
        : '${AudioConstants.extensionDot}$extension';
    final String rawPath = await PlatformIo.writeTempFile(
      bytes: bytes,
      fileName: '${AudioConstants.downloadedAudioFilePrefix}$suffix',
    );
    try {
      return await _decodeCompressedFileToBuffer(
        inputPath: rawPath,
        sourceLabel: sourceLabel,
        clipStartSec: clipStartSec,
        clipDurationSec: clipDurationSec,
      );
    } finally {
      await PlatformIo.deleteTempFileParent(rawPath);
    }
  }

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

    final String label = p.basename(trimmedPath);
    final String extension = _extractExtension(trimmedPath);
    if (extension.isNotEmpty &&
        !PlatformIo.supportedAudioExtensions.contains(extension)) {
      throw const FormatException(UiStrings.errorUnsupportedFormat);
    }

    final Uint8List rawBytes = await PlatformIo.readFileBytes(trimmedPath);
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

  /// Loads audio from a direct HTTPS audio URL (or HTTP localhost) or YouTube URL.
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

    final String host = parsedUri.host.toLowerCase();
    if (parsedUri.scheme == AudioConstants.httpScheme &&
        !AudioConstants.localhostHosts.contains(host)) {
      throw const FormatException(UiStrings.errorHttpsRequired);
    }

    if (_isYoutubeUrl(parsedUri)) {
      final String rawPath =
          await PlatformIo.downloadYoutubeAudioToTempFile(trimmedUrl);
      try {
        return await _decodeCompressedFileToBuffer(
          inputPath: rawPath,
          sourceLabel: trimmedUrl,
          clipStartSec: clipStartSec,
          clipDurationSec: clipDurationSec,
        );
      } finally {
        await PlatformIo.deleteTempFileParent(rawPath);
      }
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
      throw FormatException(
        '${UiStrings.errorDownloadFailedPrefix}${response.statusCode}',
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

    final InMemoryAudioDecoder? inMemoryDecoder = _inMemoryDecoder;
    if (inMemoryDecoder != null) {
      return inMemoryDecoder(
        bytes: bytes,
        sourceLabel: label,
        clipStartSec: clipStartSec,
        clipDurationSec: clipDurationSec,
      );
    }

    final String inferredExt = _inferExtensionFromUriOrHeaders(
      uri,
      response.headers[AudioConstants.contentTypeHeader],
    );
    final String suffix = inferredExt.isEmpty
        ? ''
        : '${AudioConstants.extensionDot}$inferredExt';
    final String rawPath = await PlatformIo.writeTempFile(
      bytes: bytes,
      fileName: '${AudioConstants.downloadedAudioFilePrefix}$suffix',
    );

    try {
      return await _decodeCompressedFileToBuffer(
        inputPath: rawPath,
        sourceLabel: label,
        clipStartSec: clipStartSec,
        clipDurationSec: clipDurationSec,
      );
    } finally {
      await PlatformIo.deleteTempFileParent(rawPath);
    }
  }

  Future<AudioBuffer> _decodeCompressedFileToBuffer({
    required String inputPath,
    required String sourceLabel,
    double? clipStartSec,
    double? clipDurationSec,
  }) async {
    final String decodedPath = await PlatformIo.allocateTempWavPath();
    try {
      await _nativeDecoder.decodeToWav(
        inputPath: inputPath,
        outputPath: decodedPath,
        startSec: clipStartSec,
        durationSec: clipDurationSec,
      );
      final Uint8List wavBytes = await PlatformIo.readFileBytes(decodedPath);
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
    } finally {
      await PlatformIo.deleteTempFileParent(decodedPath);
    }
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

  String _extractExtension(String path) {
    final String rawExt = p.extension(path);
    if (rawExt.isEmpty) {
      return '';
    }
    return rawExt.startsWith('.')
        ? rawExt.substring(1).toLowerCase()
        : rawExt.toLowerCase();
  }

  String _inferExtensionFromUriOrHeaders(Uri uri, String? contentType) {
    final String uriExt = _extractExtension(uri.path);
    if (PlatformIo.supportedAudioExtensions.contains(uriExt)) {
      return uriExt;
    }
    if (contentType != null) {
      final String lower = contentType.toLowerCase();
      if (lower.contains(AudioConstants.wavMimeSubtype) ||
          lower.contains(AudioConstants.xWavMimeSubtype) ||
          lower.contains(AudioConstants.waveMimeSubtype)) {
        return AudioConstants.wavExtension;
      }
      for (final String ext in PlatformIo.supportedAudioExtensions) {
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

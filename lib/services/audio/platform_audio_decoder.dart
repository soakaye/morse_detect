import 'package:flutter/services.dart';

import '../../constants/app_constants.dart';
import '../../constants/ui_strings.dart';
import '../platform_io.dart';

/// Contract for decoding compressed audio formats into mono PCM WAV files.
abstract interface class NativeAudioDecoder {
  /// Converts [inputPath] to a mono 16-bit PCM WAV saved at [outputPath].
  Future<void> decodeToWav({
    required String inputPath,
    required String outputPath,
    double? startSec,
    double? durationSec,
  });
}

/// Platform-backed audio decoder using OS native codecs via [MethodChannel],
/// with an FFmpeg fallback on Linux and macOS desktop.
class PlatformAudioDecoder implements NativeAudioDecoder {
  /// Creates a [PlatformAudioDecoder].
  PlatformAudioDecoder({MethodChannel? channel})
      : _channel = channel ??
            const MethodChannel(AppConstants.audioDecoderChannelName);

  final MethodChannel _channel;

  @override
  Future<void> decodeToWav({
    required String inputPath,
    required String outputPath,
    double? startSec,
    double? durationSec,
  }) async {
    if (PlatformIo.isLinuxDesktop) {
      await PlatformIo.runFfmpegDecode(
        inputPath: inputPath,
        outputPath: outputPath,
        startSec: startSec,
        durationSec: durationSec,
      );
      return;
    }

    try {
      await _channel.invokeMethod<void>(
        AppConstants.decodeToWavMethodName,
        <String, Object?>{
          AppConstants.argInputPath: inputPath,
          AppConstants.argOutputPath: outputPath,
          AppConstants.argStartSeconds: startSec,
          AppConstants.argDurationSeconds: durationSec,
        },
      );
    } on MissingPluginException {
      if (PlatformIo.isMacOsDesktop) {
        await PlatformIo.runFfmpegDecode(
          inputPath: inputPath,
          outputPath: outputPath,
          startSec: startSec,
          durationSec: durationSec,
        );
        return;
      }
      throw const FormatException(
        '${UiStrings.errorNativeDecodeFailedPrefix}${UiStrings.errorUnsupportedFormat}',
      );
    } on PlatformException catch (error) {
      if (PlatformIo.isMacOsDesktop) {
        await PlatformIo.runFfmpegDecode(
          inputPath: inputPath,
          outputPath: outputPath,
          startSec: startSec,
          durationSec: durationSec,
        );
        return;
      }
      final String detail = error.message ?? error.code;
      throw FormatException(
        '${UiStrings.errorNativeDecodeFailedPrefix}$detail',
      );
    }
  }
}

import 'package:flutter/services.dart';

import '../../constants/app_constants.dart';
import '../../constants/ui_strings.dart';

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

/// Platform-backed audio decoder using OS native codecs via [MethodChannel].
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
      throw const FormatException(
        '${UiStrings.errorNativeDecodeFailedPrefix}${UiStrings.errorUnsupportedFormat}',
      );
    } on PlatformException catch (error) {
      final String detail = error.message ?? error.code;
      throw FormatException(
        '${UiStrings.errorNativeDecodeFailedPrefix}$detail',
      );
    }
  }
}

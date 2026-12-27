import 'dart:io';

import 'package:flutter/services.dart';

import '../../constants/app_constants.dart';
import '../../constants/audio_constants.dart';
import '../../constants/math_constants.dart';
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

/// Platform-backed audio decoder using OS native codecs via [MethodChannel],
/// with an optional FFmpeg fallback on Linux desktop.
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
    if (Platform.isLinux) {
      await _decodeWithFfmpegOnLinux(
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

  Future<void> _decodeWithFfmpegOnLinux({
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
}

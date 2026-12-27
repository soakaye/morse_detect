import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import '../../constants/audio_constants.dart';
import '../../constants/math_constants.dart';
import '../../constants/ui_strings.dart';
import '../../models/audio_buffer.dart';

/// Pure-Dart RIFF/WAVE decoder and 16-bit mono PCM encoder.
abstract final class WavCodec {
  /// Returns true when [bytes] starts with valid RIFF and WAVE markers.
  static bool isWavBytes(Uint8List bytes) {
    if (bytes.length < AudioConstants.riffHeaderSizeBytes) {
      return false;
    }
    final String riffId = ascii.decode(
      bytes.sublist(0, AudioConstants.riffChunkSizeOffset),
      allowInvalid: true,
    );
    final String waveId = ascii.decode(
      bytes.sublist(
        AudioConstants.wavOffsetWave,
        AudioConstants.riffHeaderSizeBytes,
      ),
      allowInvalid: true,
    );
    return riffId == AudioConstants.riffChunkId &&
        waveId == AudioConstants.waveFormatId;
  }

  /// Decodes WAV [bytes] into a normalized mono [AudioBuffer].
  ///
  /// Supports 8/16/24/32-bit PCM, 32-bit IEEE float, and WAVE_FORMAT_EXTENSIBLE
  /// containers with arbitrary channel counts. Optional [clipStartSec] and
  /// [clipDurationSec] slice the decoded audio while recording track offset.
  static AudioBuffer decodeBytes(
    Uint8List bytes, {
    required String sourceLabel,
    double? clipStartSec,
    double? clipDurationSec,
  }) {
    if (!isWavBytes(bytes)) {
      throw const FormatException(UiStrings.errorInvalidWavHeader);
    }

    final ByteData data = ByteData.sublistView(bytes);
    int offset = AudioConstants.riffHeaderSizeBytes;
    int audioFormat = 0;
    int numChannels = 0;
    int sampleRate = 0;
    int bitsPerSample = 0;
    int dataStartOffset = 0;
    int dataSizeBytes = 0;
    bool foundFmt = false;
    bool foundData = false;

    while (offset + AudioConstants.chunkHeaderSizeBytes <= bytes.length) {
      final String chunkId = ascii.decode(
        bytes.sublist(offset, offset + AudioConstants.riffChunkSizeOffset),
        allowInvalid: true,
      );
      final int chunkSize = data.getUint32(
        offset + AudioConstants.riffChunkSizeOffset,
        Endian.little,
      );
      final int payloadStart = offset + AudioConstants.chunkHeaderSizeBytes;
      final int availablePayload = bytes.length - payloadStart;
      final int safeChunkSize = math.min(chunkSize, availablePayload);

      if (chunkId == AudioConstants.fmtChunkId &&
          safeChunkSize >= AudioConstants.fmtChunkSizePcm) {
        audioFormat = data.getUint16(
          payloadStart + AudioConstants.fmtAudioFormatOffset,
          Endian.little,
        );
        numChannels = data.getUint16(
          payloadStart + AudioConstants.fmtNumChannelsOffset,
          Endian.little,
        );
        sampleRate = data.getUint32(
          payloadStart + AudioConstants.fmtSampleRateOffset,
          Endian.little,
        );
        bitsPerSample = data.getUint16(
          payloadStart + AudioConstants.fmtBitsPerSampleOffset,
          Endian.little,
        );

        if (audioFormat == AudioConstants.audioFormatExtensible &&
            safeChunkSize >= AudioConstants.extensibleMinFmtSize) {
          audioFormat = data.getUint16(
            payloadStart + AudioConstants.extensibleSubFormatOffset,
            Endian.little,
          );
        }
        foundFmt = true;
      } else if (chunkId == AudioConstants.dataChunkId) {
        dataStartOffset = payloadStart;
        dataSizeBytes = safeChunkSize;
        foundData = true;
      }

      final int paddedChunkSize = chunkSize.isOdd
          ? chunkSize + MathConstants.intOne
          : chunkSize;
      offset = payloadStart + paddedChunkSize;
    }

    if (!foundFmt || !foundData || numChannels <= 0 || sampleRate <= 0) {
      throw const FormatException(UiStrings.errorInvalidWavHeader);
    }

    final int bytesPerSample = bitsPerSample ~/ AudioConstants.bitsPerByte;
    final int frameStride = bytesPerSample * numChannels;
    if (bytesPerSample <= 0 || frameStride <= 0) {
      throw const FormatException(UiStrings.errorUnsupportedWavEncoding);
    }

    final int totalFrames = dataSizeBytes ~/ frameStride;
    final double effectiveStartSec =
        (clipStartSec != null && clipStartSec > 0.0) ? clipStartSec : 0.0;
    final int startFrame = math.min(
      totalFrames,
      (effectiveStartSec * sampleRate).floor(),
    );
    final int requestedEndFrame =
        (clipDurationSec != null && clipDurationSec > 0.0)
            ? startFrame + (clipDurationSec * sampleRate).round()
            : totalFrames;
    final int endFrame = math.min(totalFrames, requestedEndFrame);
    final int frameCount = math.max(0, endFrame - startFrame);

    final Float64List mono = Float64List(frameCount);
    for (int frameIndex = 0; frameIndex < frameCount; frameIndex++) {
      final int frameOffset =
          dataStartOffset + (startFrame + frameIndex) * frameStride;
      double channelSum = 0.0;
      for (int ch = 0; ch < numChannels; ch++) {
        final int sampleOffset = frameOffset + ch * bytesPerSample;
        channelSum += _readNormalizedSample(
          data,
          sampleOffset,
          audioFormat,
          bitsPerSample,
        );
      }
      mono[frameIndex] = channelSum / numChannels;
    }

    return AudioBuffer(
      samples: mono,
      sampleRateHz: sampleRate,
      sourceLabel: sourceLabel,
      baseOffsetSeconds: startFrame / sampleRate,
    );
  }

  /// Encodes normalized mono [samples] into a standard 16-bit PCM WAV byte array.
  static Uint8List encodeMonoPcm16(Float64List samples, int sampleRateHz) {
    final int dataByteLength = samples.length * AudioConstants.bytesPerSample16;
    final int totalFileSize = AudioConstants.wavHeaderSizeBytes + dataByteLength;
    final Uint8List outBytes = Uint8List(totalFileSize);
    final ByteData header = ByteData.sublistView(outBytes);

    _writeAscii(outBytes, 0, AudioConstants.riffChunkId);
    header.setUint32(
      AudioConstants.riffChunkSizeOffset,
      AudioConstants.riffHeaderOverheadBytes + dataByteLength,
      Endian.little,
    );
    _writeAscii(
      outBytes,
      AudioConstants.wavOffsetWave,
      AudioConstants.waveFormatId,
    );
    _writeAscii(
      outBytes,
      AudioConstants.wavOffsetFmt,
      AudioConstants.fmtChunkId,
    );
    header.setUint32(
      AudioConstants.wavOffsetFmtSize,
      AudioConstants.fmtChunkSizePcm,
      Endian.little,
    );
    header.setUint16(
      AudioConstants.wavOffsetAudioFormat,
      AudioConstants.audioFormatPcm,
      Endian.little,
    );
    header.setUint16(
      AudioConstants.wavOffsetNumChannels,
      AudioConstants.monoChannelCount,
      Endian.little,
    );
    header.setUint32(
      AudioConstants.wavOffsetSampleRate,
      sampleRateHz,
      Endian.little,
    );
    final int byteRate = sampleRateHz *
        AudioConstants.monoChannelCount *
        AudioConstants.bytesPerSample16;
    header.setUint32(
      AudioConstants.wavOffsetByteRate,
      byteRate,
      Endian.little,
    );
    const int blockAlign =
        AudioConstants.monoChannelCount * AudioConstants.bytesPerSample16;
    header.setUint16(
      AudioConstants.wavOffsetBlockAlign,
      blockAlign,
      Endian.little,
    );
    header.setUint16(
      AudioConstants.wavOffsetBitsPerSample,
      AudioConstants.pcm16BitDepth,
      Endian.little,
    );
    _writeAscii(
      outBytes,
      AudioConstants.wavOffsetDataId,
      AudioConstants.dataChunkId,
    );
    header.setUint32(
      AudioConstants.wavOffsetDataSize,
      dataByteLength,
      Endian.little,
    );

    int writeOffset = AudioConstants.wavHeaderSizeBytes;
    for (int index = 0; index < samples.length; index++) {
      final double clamped = samples[index].clamp(
        MathConstants.doubleMinusOne,
        MathConstants.doubleOne,
      );
      final int pcmValue = (clamped * AudioConstants.pcm16MaxPositive)
          .round()
          .clamp(
            AudioConstants.pcm16MinNegative,
            AudioConstants.pcm16MaxPositive,
          );
      header.setInt16(writeOffset, pcmValue, Endian.little);
      writeOffset += AudioConstants.bytesPerSample16;
    }

    return outBytes;
  }

  static double _readNormalizedSample(
    ByteData data,
    int offset,
    int audioFormat,
    int bitsPerSample,
  ) {
    if (audioFormat == AudioConstants.audioFormatIeeeFloat &&
        bitsPerSample == AudioConstants.pcm32BitDepth) {
      return data.getFloat32(offset, Endian.little).toDouble();
    }
    if (audioFormat != AudioConstants.audioFormatPcm) {
      throw const FormatException(UiStrings.errorUnsupportedWavEncoding);
    }

    switch (bitsPerSample) {
      case AudioConstants.pcm8BitDepth:
        final int unsignedByte = data.getUint8(offset);
        return (unsignedByte - AudioConstants.pcm8ZeroOffset) /
            AudioConstants.pcm8Scale;
      case AudioConstants.pcm16BitDepth:
        return data.getInt16(offset, Endian.little) / AudioConstants.pcm16Scale;
      case AudioConstants.pcm24BitDepth:
        final int byte0 = data.getUint8(offset);
        final int byte1 = data.getUint8(offset + MathConstants.intOne);
        final int byte2 = data.getUint8(offset + MathConstants.intTwo);
        int raw = byte0 |
            (byte1 << MathConstants.intBitShift8) |
            (byte2 << MathConstants.intBitShift16);
        if ((raw & AudioConstants.pcm24SignBit) != 0) {
          raw -= AudioConstants.pcm24SignExtend;
        }
        return raw / AudioConstants.pcm24Scale;
      case AudioConstants.pcm32BitDepth:
        return data.getInt32(offset, Endian.little) / AudioConstants.pcm32Scale;
      default:
        throw const FormatException(UiStrings.errorUnsupportedWavEncoding);
    }
  }

  static void _writeAscii(Uint8List target, int offset, String text) {
    final List<int> encoded = ascii.encode(text);
    for (int index = 0; index < encoded.length; index++) {
      target[offset + index] = encoded[index];
    }
  }
}

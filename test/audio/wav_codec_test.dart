import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:morse_detect/constants/audio_constants.dart';
import 'package:morse_detect/constants/math_constants.dart';
import 'package:morse_detect/models/audio_buffer.dart';
import 'package:morse_detect/services/audio/wav_codec.dart';

import '../test_constants.dart';

Uint8List _buildCustomWav({
  required int audioFormat,
  required int channels,
  required int sampleRate,
  required int bitsPerSample,
  required Uint8List pcmBytes,
}) {
  final int totalSize = AudioConstants.wavHeaderSizeBytes + pcmBytes.length;
  final Uint8List out = Uint8List(totalSize);
  final ByteData bd = ByteData.sublistView(out);

  void writeTag(int offset, String tag) {
    final List<int> bytes = ascii.encode(tag);
    for (int i = 0; i < bytes.length; i++) {
      out[offset + i] = bytes[i];
    }
  }

  writeTag(0, AudioConstants.riffChunkId);
  bd.setUint32(
    AudioConstants.riffChunkSizeOffset,
    AudioConstants.riffHeaderOverheadBytes + pcmBytes.length,
    Endian.little,
  );
  writeTag(AudioConstants.wavOffsetWave, AudioConstants.waveFormatId);
  writeTag(AudioConstants.wavOffsetFmt, AudioConstants.fmtChunkId);
  bd.setUint32(
    AudioConstants.wavOffsetFmtSize,
    AudioConstants.fmtChunkSizePcm,
    Endian.little,
  );
  bd.setUint16(
    AudioConstants.wavOffsetAudioFormat,
    audioFormat,
    Endian.little,
  );
  bd.setUint16(AudioConstants.wavOffsetNumChannels, channels, Endian.little);
  bd.setUint32(AudioConstants.wavOffsetSampleRate, sampleRate, Endian.little);
  final int bytesPerSample = bitsPerSample ~/ AudioConstants.bitsPerByte;
  bd.setUint32(
    AudioConstants.wavOffsetByteRate,
    sampleRate * channels * bytesPerSample,
    Endian.little,
  );
  bd.setUint16(
    AudioConstants.wavOffsetBlockAlign,
    channels * bytesPerSample,
    Endian.little,
  );
  bd.setUint16(
    AudioConstants.wavOffsetBitsPerSample,
    bitsPerSample,
    Endian.little,
  );
  writeTag(AudioConstants.wavOffsetDataId, AudioConstants.dataChunkId);
  bd.setUint32(AudioConstants.wavOffsetDataSize, pcmBytes.length, Endian.little);
  out.setRange(AudioConstants.wavHeaderSizeBytes, totalSize, pcmBytes);
  return out;
}

void main() {
  group('WavCodec', () {
    test('round-trips 16-bit mono PCM WAV with clipping support', () {
      const int sampleRate = TestConstants.sampleRate;
      final Float64List input = Float64List(sampleRate);
      for (int i = 0; i < sampleRate; i++) {
        final double t = i / sampleRate;
        input[i] = TestConstants.toneAmplitude *
            math.sin(MathConstants.twoPi * TestConstants.carrierHz * t);
      }

      final Uint8List encoded = WavCodec.encodeMonoPcm16(input, sampleRate);
      expect(WavCodec.isWavBytes(encoded), isTrue);

      final AudioBuffer full = WavCodec.decodeBytes(
        encoded,
        sourceLabel: TestConstants.testSourceLabel,
      );
      expect(full.sampleRateHz, sampleRate);
      expect(full.samples.length, sampleRate);
      for (int i = 0; i < TestConstants.wavTestFrames; i++) {
        expect(
          (full.samples[i] - input[i]).abs(),
          lessThan(TestConstants.pcm16Tolerance),
        );
      }

      final AudioBuffer clipped = WavCodec.decodeBytes(
        encoded,
        sourceLabel: TestConstants.testSourceLabel,
        clipStartSec: TestConstants.wavClipStartSec,
        clipDurationSec: TestConstants.wavClipDurationSec,
      );
      expect(
        (clipped.baseOffsetSeconds - TestConstants.wavClipStartSec).abs(),
        lessThan(TestConstants.strictTolerance),
      );
      expect(
        (clipped.durationSeconds - TestConstants.wavClipDurationSec).abs(),
        lessThan(TestConstants.strictTolerance),
      );
    });

    test('decodes 8-bit PCM, 24-bit PCM, and 32-bit IEEE float stereo WAVs', () {
      const int frames = TestConstants.wavTestFrames;

      // 8-bit unsigned mono
      final Uint8List pcm8 = Uint8List(frames);
      for (int i = 0; i < frames; i++) {
        pcm8[i] = (AudioConstants.pcm8ZeroOffset +
                MathConstants.doubleHalf * AudioConstants.pcm8Scale)
            .round();
      }
      final AudioBuffer decoded8 = WavCodec.decodeBytes(
        _buildCustomWav(
          audioFormat: AudioConstants.audioFormatPcm,
          channels: AudioConstants.monoChannelCount,
          sampleRate: TestConstants.sampleRate,
          bitsPerSample: AudioConstants.pcm8BitDepth,
          pcmBytes: pcm8,
        ),
        sourceLabel: TestConstants.testSourceLabel,
      );
      expect(
        (decoded8.samples.first - MathConstants.doubleHalf).abs(),
        lessThan(TestConstants.pcm8Tolerance),
      );

      // 32-bit IEEE float stereo (L = +1.0, R = 0.0 -> mono average = +0.5)
      final Uint8List floatStereo = Uint8List(
        frames * TestConstants.stereoChannels * AudioConstants.bytesPerSample32,
      );
      final ByteData floatBd = ByteData.sublistView(floatStereo);
      int pos = 0;
      for (int i = 0; i < frames; i++) {
        floatBd.setFloat32(pos, MathConstants.doubleOne, Endian.little);
        pos += AudioConstants.bytesPerSample32;
        floatBd.setFloat32(pos, 0.0, Endian.little);
        pos += AudioConstants.bytesPerSample32;
      }
      final AudioBuffer decodedFloat = WavCodec.decodeBytes(
        _buildCustomWav(
          audioFormat: AudioConstants.audioFormatIeeeFloat,
          channels: TestConstants.stereoChannels,
          sampleRate: TestConstants.sampleRate,
          bitsPerSample: AudioConstants.pcm32BitDepth,
          pcmBytes: floatStereo,
        ),
        sourceLabel: TestConstants.testSourceLabel,
      );
      expect(
        (decodedFloat.samples.first - MathConstants.doubleHalf).abs(),
        lessThan(TestConstants.strictTolerance),
      );
    });

    test('rejects invalid non-WAV bytes with FormatException', () {
      final Uint8List garbage = Uint8List(AudioConstants.wavHeaderSizeBytes);
      expect(
        () => WavCodec.decodeBytes(
          garbage,
          sourceLabel: TestConstants.testSourceLabel,
        ),
        throwsFormatException,
      );
    });
  });
}

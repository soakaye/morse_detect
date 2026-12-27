import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:morse_detect/constants/audio_constants.dart';
import 'package:morse_detect/models/audio_buffer.dart';
import 'package:morse_detect/services/audio/audio_loader.dart';
import 'package:morse_detect/services/audio/wav_codec.dart';

import '../fixtures/synthetic_morse_generator.dart';
import '../test_constants.dart';

void main() {
  group('AudioLoader', () {
    test('loads local WAV file and direct HTTP WAV URL cleanly', () async {
      final AudioBuffer synthetic = SyntheticMorseGenerator.generate(
        pattern: TestConstants.patternSos,
      );
      final Uint8List wavBytes = WavCodec.encodeMonoPcm16(
        synthetic.samples,
        synthetic.sampleRateHz,
      );

      final Directory tempDir =
          await Directory.systemTemp.createTemp(AudioConstants.tempSessionPrefix);
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final String wavPath =
          '${tempDir.path}${AudioConstants.pathSeparator}${TestConstants.testSourceLabel}';
      await File(wavPath).writeAsBytes(wavBytes, flush: true);

      final MockClient mockHttp = MockClient((http.Request request) async {
        return http.Response.bytes(
          wavBytes,
          AudioConstants.httpStatusOk,
          headers: <String, String>{
            AudioConstants.contentTypeHeader: AudioConstants.wavMimeType,
          },
        );
      });

      final AudioLoader loader = AudioLoader(httpClient: mockHttp);
      addTearDown(loader.dispose);

      final AudioBuffer fromBytes = await loader.loadFromBytes(
        bytes: wavBytes,
        sourceLabel: TestConstants.testSourceLabel,
      );
      expect(fromBytes.sampleRateHz, synthetic.sampleRateHz);
      expect(fromBytes.samples.length, synthetic.samples.length);

      final AudioBuffer fromFile = await loader.loadFromFile(filePath: wavPath);
      expect(fromFile.sampleRateHz, synthetic.sampleRateHz);
      expect(fromFile.samples.length, synthetic.samples.length);

      final AudioBuffer fromUrl = await loader.loadFromUrl(
        url: TestConstants.fakeUrlValid,
      );
      expect(fromUrl.sampleRateHz, synthetic.sampleRateHz);
      expect(fromUrl.samples.length, synthetic.samples.length);
    });

    test('validates empty path, unsupported extension, and invalid URL scheme',
        () async {
      final AudioLoader loader = AudioLoader();
      addTearDown(loader.dispose);

      await expectLater(
        loader.loadFromFile(filePath: ''),
        throwsFormatException,
      );
      await expectLater(
        loader.loadFromFile(filePath: TestConstants.fakeUnsupportedFilePath),
        throwsFormatException,
      );
      await expectLater(
        loader.loadFromUrl(url: ''),
        throwsFormatException,
      );
      await expectLater(
        loader.loadFromUrl(url: TestConstants.fakeUrlInvalidScheme),
        throwsFormatException,
      );
    });

    test('uses in-memory decoder for non-WAV bytes and direct URLs on web',
        () async {
      final AudioBuffer expected = SyntheticMorseGenerator.generate(
        pattern: TestConstants.patternSos,
      );
      final Uint8List fakeCompressed = Uint8List.fromList(<int>[1, 2, 3, 4]);

      final List<String> decodedLabels = <String>[];
      final MockClient mockHttp = MockClient((http.Request request) async {
        return http.Response.bytes(
          fakeCompressed,
          AudioConstants.httpStatusOk,
          headers: <String, String>{
            AudioConstants.contentTypeHeader:
                '${AudioConstants.audioMimePrefix}mpeg',
          },
        );
      });

      final AudioLoader loader = AudioLoader(
        httpClient: mockHttp,
        inMemoryDecoder: ({
          required Uint8List bytes,
          required String sourceLabel,
          double? clipStartSec,
          double? clipDurationSec,
        }) async {
          decodedLabels.add(sourceLabel);
          return expected;
        },
      );
      addTearDown(loader.dispose);

      final AudioBuffer fromBytes = await loader.loadFromBytes(
        bytes: fakeCompressed,
        sourceLabel: 'sample.mp3',
      );
      final AudioBuffer fromUrl = await loader.loadFromUrl(
        url: TestConstants.fakeUrlValid,
      );

      expect(fromBytes.samples.length, expected.samples.length);
      expect(fromUrl.samples.length, expected.samples.length);
      expect(decodedLabels, <String>[
        'sample.mp3',
        TestConstants.fakeUrlValid,
      ]);
    });

    test('enforces HTTPS for non-localhost URLs and allows localhost HTTP',
        () async {
      final AudioBuffer synthetic = SyntheticMorseGenerator.generate(
        pattern: TestConstants.patternSos,
      );
      final Uint8List wavBytes = WavCodec.encodeMonoPcm16(
        synthetic.samples,
        synthetic.sampleRateHz,
      );
      final MockClient mockHttp = MockClient((http.Request request) async {
        return http.Response.bytes(
          wavBytes,
          AudioConstants.httpStatusOk,
          headers: <String, String>{
            AudioConstants.contentTypeHeader: AudioConstants.wavMimeType,
          },
        );
      });
      final AudioLoader loader = AudioLoader(httpClient: mockHttp);
      addTearDown(loader.dispose);

      await expectLater(
        loader.loadFromUrl(url: 'http://example.com/sample.wav'),
        throwsFormatException,
      );

      final AudioBuffer localBuffer = await loader.loadFromUrl(
        url: 'http://localhost:8080/sample.wav',
      );
      expect(localBuffer.samples.length, synthetic.samples.length);
    });

    test('rejects WebM bytes on platforms without native WebM decoding', () async {
      final AudioLoader loader = AudioLoader();
      addTearDown(loader.dispose);
      final Uint8List nonWav = Uint8List.fromList(<int>[0x1A, 0x45, 0xDF, 0xA3]);
      if (Platform.isMacOS || Platform.isIOS || Platform.isWindows || Platform.isLinux) {
        await expectLater(
          loader.loadFromBytes(bytes: nonWav, sourceLabel: 'clip.webm'),
          throwsFormatException,
        );
      }
    });
  });
}

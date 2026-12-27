import AVFoundation
import Cocoa
import FlutterMacOS

private enum MacAudioDecoderConstants {
  static let channelName = "com.soakaye.morse_detect/audio_decoder"
  static let methodDecodeToWav = "decodeToWav"
  static let argInputPath = "inputPath"
  static let argOutputPath = "outputPath"
  static let argStartSeconds = "startSeconds"
  static let argDurationSeconds = "durationSeconds"
  static let errorCodeInvalidArgs = "INVALID_ARGUMENTS"
  static let errorCodeDecodeFailed = "DECODE_FAILED"
  static let errorMsgMissingPaths = "Input and output file paths are required."
  static let errorMsgNoAudioTrack = "No audio track found in the input media file."
  static let errorMsgReaderFailed = "AVAssetReader failed while decoding audio."
  static let riffId = "RIFF"
  static let waveId = "WAVE"
  static let fmtId = "fmt "
  static let dataId = "data"
  static let riffOverhead: UInt32 = 36
  static let fmtChunkSize: UInt32 = 16
  static let audioFormatPcm: UInt16 = 1
  static let monoChannels: UInt16 = 1
  static let bitsPerSample: UInt16 = 16
  static let bytesPerSample16: UInt32 = 2
  static let defaultSampleRate: Int = 44100
  static let timeScale: CMTimeScale = 600
}

private enum MacAudioDecoder {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: MacAudioDecoderConstants.channelName,
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { call, result in
      guard call.method == MacAudioDecoderConstants.methodDecodeToWav else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard
        let args = call.arguments as? [String: Any],
        let inputPath = args[MacAudioDecoderConstants.argInputPath] as? String,
        let outputPath = args[MacAudioDecoderConstants.argOutputPath] as? String,
        !inputPath.isEmpty,
        !outputPath.isEmpty
      else {
        result(
          FlutterError(
            code: MacAudioDecoderConstants.errorCodeInvalidArgs,
            message: MacAudioDecoderConstants.errorMsgMissingPaths,
            details: nil
          )
        )
        return
      }

      let startSeconds = args[MacAudioDecoderConstants.argStartSeconds] as? Double
      let durationSeconds = args[MacAudioDecoderConstants.argDurationSeconds] as? Double

      DispatchQueue.global(qos: .userInitiated).async {
        do {
          try decodeToMonoWav(
            inputPath: inputPath,
            outputPath: outputPath,
            startSeconds: startSeconds,
            durationSeconds: durationSeconds
          )
          DispatchQueue.main.async {
            result(nil)
          }
        } catch {
          DispatchQueue.main.async {
            result(
              FlutterError(
                code: MacAudioDecoderConstants.errorCodeDecodeFailed,
                message: error.localizedDescription,
                details: nil
              )
            )
          }
        }
      }
    }
  }

  private static func decodeToMonoWav(
    inputPath: String,
    outputPath: String,
    startSeconds: Double?,
    durationSeconds: Double?
  ) throws {
    let inputUrl = URL(fileURLWithPath: inputPath)
    let asset = AVURLAsset(url: inputUrl)
    guard let audioTrack = asset.tracks(withMediaType: .audio).first else {
      throw NSError(
        domain: MacAudioDecoderConstants.channelName,
        code: 0,
        userInfo: [NSLocalizedDescriptionKey: MacAudioDecoderConstants.errorMsgNoAudioTrack]
      )
    }

    var sampleRate = MacAudioDecoderConstants.defaultSampleRate
    if let desc = audioTrack.formatDescriptions.first {
      let asbdPtr = CMAudioFormatDescriptionGetStreamBasicDescription(desc as! CMAudioFormatDescription)
      if let asbd = asbdPtr?.pointee, asbd.mSampleRate > 0 {
        sampleRate = Int(asbd.mSampleRate)
      }
    }

    let reader = try AVAssetReader(asset: asset)
    if let start = startSeconds, start > 0 {
      let startTime = CMTime(seconds: start, preferredTimescale: MacAudioDecoderConstants.timeScale)
      if let dur = durationSeconds, dur > 0 {
        let durTime = CMTime(seconds: dur, preferredTimescale: MacAudioDecoderConstants.timeScale)
        reader.timeRange = CMTimeRange(start: startTime, duration: durTime)
      } else {
        reader.timeRange = CMTimeRange(start: startTime, duration: CMTime.positiveInfinity)
      }
    } else if let dur = durationSeconds, dur > 0 {
      let durTime = CMTime(seconds: dur, preferredTimescale: MacAudioDecoderConstants.timeScale)
      reader.timeRange = CMTimeRange(start: CMTime.zero, duration: durTime)
    }

    let outputSettings: [String: Any] = [
      AVFormatIDKey: kAudioFormatLinearPCM,
      AVSampleRateKey: sampleRate,
      AVNumberOfChannelsKey: Int(MacAudioDecoderConstants.monoChannels),
      AVLinearPCMBitDepthKey: Int(MacAudioDecoderConstants.bitsPerSample),
      AVLinearPCMIsBigEndianKey: false,
      AVLinearPCMIsFloatKey: false,
      AVLinearPCMIsNonInterleaved: false,
    ]
    let output = AVAssetReaderTrackOutput(track: audioTrack, outputSettings: outputSettings)
    reader.add(output)
    reader.startReading()

    var pcmData = Data()
    while let sampleBuffer = output.copyNextSampleBuffer() {
      if let blockBuffer = CMSampleBufferGetDataBuffer(sampleBuffer) {
        let length = CMBlockBufferGetDataLength(blockBuffer)
        if length > 0 {
          var chunk = Data(count: length)
          chunk.withUnsafeMutableBytes { rawBuffer in
            if let base = rawBuffer.baseAddress {
              CMBlockBufferCopyDataBytes(
                blockBuffer,
                atOffset: 0,
                dataLength: length,
                destination: base
              )
            }
          }
          pcmData.append(chunk)
        }
      }
    }

    if reader.status == .failed {
      throw reader.error ?? NSError(
        domain: MacAudioDecoderConstants.channelName,
        code: 0,
        userInfo: [NSLocalizedDescriptionKey: MacAudioDecoderConstants.errorMsgReaderFailed]
      )
    }

    let wavData = buildWavData(sampleRate: UInt32(sampleRate), pcmData: pcmData)
    try wavData.write(to: URL(fileURLWithPath: outputPath), options: .atomic)
  }

  private static func buildWavData(sampleRate: UInt32, pcmData: Data) -> Data {
    var wav = Data()
    let dataLength = UInt32(pcmData.count)
    let riffSize = MacAudioDecoderConstants.riffOverhead + dataLength
    let byteRate = sampleRate * MacAudioDecoderConstants.bytesPerSample16
    let blockAlign = UInt16(MacAudioDecoderConstants.bytesPerSample16)

    wav.append(contentsOf: MacAudioDecoderConstants.riffId.utf8)
    appendLittleEndian(riffSize, to: &wav)
    wav.append(contentsOf: MacAudioDecoderConstants.waveId.utf8)
    wav.append(contentsOf: MacAudioDecoderConstants.fmtId.utf8)
    appendLittleEndian(MacAudioDecoderConstants.fmtChunkSize, to: &wav)
    appendLittleEndian(MacAudioDecoderConstants.audioFormatPcm, to: &wav)
    appendLittleEndian(MacAudioDecoderConstants.monoChannels, to: &wav)
    appendLittleEndian(sampleRate, to: &wav)
    appendLittleEndian(byteRate, to: &wav)
    appendLittleEndian(blockAlign, to: &wav)
    appendLittleEndian(MacAudioDecoderConstants.bitsPerSample, to: &wav)
    wav.append(contentsOf: MacAudioDecoderConstants.dataId.utf8)
    appendLittleEndian(dataLength, to: &wav)
    wav.append(pcmData)
    return wav
  }

  private static func appendLittleEndian<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
    var le = value.littleEndian
    withUnsafeBytes(of: &le) { bytes in
      data.append(contentsOf: bytes)
    }
  }
}

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    MacAudioDecoder.register(messenger: flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
  }
}

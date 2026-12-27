import AVFoundation
import Flutter
import UIKit

private enum AppleAudioDecoderConstants {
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
  static let errorMsgFileTooLarge = "Decoded audio exceeds the 4 GB WAV file limit."
  static let errorMsgFileOpen = "Failed to open output WAV file for writing."
  static let riffId = "RIFF"
  static let waveId = "WAVE"
  static let fmtId = "fmt "
  static let dataId = "data"
  static let wavHeaderSize = 44
  static let riffOverhead: UInt32 = 36
  static let maxWavDataBytes: UInt64 = UInt64(UInt32.max) - 36
  static let fmtChunkSize: UInt32 = 16
  static let audioFormatPcm: UInt16 = 1
  static let monoChannels: UInt16 = 1
  static let bitsPerSample: UInt16 = 16
  static let bytesPerSample16: UInt32 = 2
  static let defaultSampleRate: Int = 44100
  static let timeScale: CMTimeScale = 600
}

private enum AppleAudioDecoder {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: AppleAudioDecoderConstants.channelName,
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { call, result in
      guard call.method == AppleAudioDecoderConstants.methodDecodeToWav else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard
        let args = call.arguments as? [String: Any],
        let inputPath = args[AppleAudioDecoderConstants.argInputPath] as? String,
        let outputPath = args[AppleAudioDecoderConstants.argOutputPath] as? String,
        !inputPath.isEmpty,
        !outputPath.isEmpty
      else {
        result(
          FlutterError(
            code: AppleAudioDecoderConstants.errorCodeInvalidArgs,
            message: AppleAudioDecoderConstants.errorMsgMissingPaths,
            details: nil
          )
        )
        return
      }

      let startSeconds = args[AppleAudioDecoderConstants.argStartSeconds] as? Double
      let durationSeconds = args[AppleAudioDecoderConstants.argDurationSeconds] as? Double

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
                code: AppleAudioDecoderConstants.errorCodeDecodeFailed,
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
    let outputUrl = URL(fileURLWithPath: outputPath)
    let asset = AVURLAsset(url: inputUrl)
    guard let audioTrack = asset.tracks(withMediaType: .audio).first else {
      throw NSError(
        domain: AppleAudioDecoderConstants.channelName,
        code: 0,
        userInfo: [NSLocalizedDescriptionKey: AppleAudioDecoderConstants.errorMsgNoAudioTrack]
      )
    }

    var sampleRate = AppleAudioDecoderConstants.defaultSampleRate
    if let rawDesc = audioTrack.formatDescriptions.first,
       CFGetTypeID(rawDesc as CFTypeRef) == CMFormatDescriptionGetTypeID() {
      let audioDesc = unsafeBitCast(rawDesc as AnyObject, to: CMAudioFormatDescription.self)
      if let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(audioDesc)?.pointee,
         asbd.mSampleRate > 0 {
        sampleRate = Int(asbd.mSampleRate)
      }
    }

    let reader = try AVAssetReader(asset: asset)
    if let start = startSeconds, start > 0 {
      let startTime = CMTime(seconds: start, preferredTimescale: AppleAudioDecoderConstants.timeScale)
      if let dur = durationSeconds, dur > 0 {
        let durTime = CMTime(seconds: dur, preferredTimescale: AppleAudioDecoderConstants.timeScale)
        reader.timeRange = CMTimeRange(start: startTime, duration: durTime)
      } else {
        reader.timeRange = CMTimeRange(start: startTime, duration: CMTime.positiveInfinity)
      }
    } else if let dur = durationSeconds, dur > 0 {
      let durTime = CMTime(seconds: dur, preferredTimescale: AppleAudioDecoderConstants.timeScale)
      reader.timeRange = CMTimeRange(start: CMTime.zero, duration: durTime)
    }

    let outputSettings: [String: Any] = [
      AVFormatIDKey: kAudioFormatLinearPCM,
      AVSampleRateKey: sampleRate,
      AVNumberOfChannelsKey: Int(AppleAudioDecoderConstants.monoChannels),
      AVLinearPCMBitDepthKey: Int(AppleAudioDecoderConstants.bitsPerSample),
      AVLinearPCMIsBigEndianKey: false,
      AVLinearPCMIsFloatKey: false,
      AVLinearPCMIsNonInterleaved: false,
    ]
    let output = AVAssetReaderTrackOutput(track: audioTrack, outputSettings: outputSettings)
    reader.add(output)
    reader.startReading()

    guard FileManager.default.createFile(atPath: outputPath, contents: nil),
          let fileHandle = try? FileHandle(forWritingTo: outputUrl) else {
      throw NSError(
        domain: AppleAudioDecoderConstants.channelName,
        code: 0,
        userInfo: [NSLocalizedDescriptionKey: AppleAudioDecoderConstants.errorMsgFileOpen]
      )
    }

    var succeeded = false
    defer {
      try? fileHandle.close()
      if !succeeded {
        try? FileManager.default.removeItem(at: outputUrl)
      }
    }

    // Reserve placeholder WAV header and stream decoded PCM chunks directly to disk.
    try fileHandle.write(contentsOf: Data(count: AppleAudioDecoderConstants.wavHeaderSize))
    var totalDataBytes: UInt64 = 0

    while let sampleBuffer = output.copyNextSampleBuffer() {
      if let blockBuffer = CMSampleBufferGetDataBuffer(sampleBuffer) {
        let length = CMBlockBufferGetDataLength(blockBuffer)
        if length > 0 {
          let nextTotal = totalDataBytes + UInt64(length)
          if nextTotal > AppleAudioDecoderConstants.maxWavDataBytes {
            reader.cancelReading()
            throw NSError(
              domain: AppleAudioDecoderConstants.channelName,
              code: 0,
              userInfo: [NSLocalizedDescriptionKey: AppleAudioDecoderConstants.errorMsgFileTooLarge]
            )
          }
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
          try fileHandle.write(contentsOf: chunk)
          totalDataBytes = nextTotal
        }
      }
    }

    if reader.status == .failed {
      throw reader.error ?? NSError(
        domain: AppleAudioDecoderConstants.channelName,
        code: 0,
        userInfo: [NSLocalizedDescriptionKey: AppleAudioDecoderConstants.errorMsgReaderFailed]
      )
    }

    let header = buildWavHeader(sampleRate: UInt32(sampleRate), dataLength: UInt32(totalDataBytes))
    try fileHandle.seek(toOffset: 0)
    try fileHandle.write(contentsOf: header)
    succeeded = true
  }

  private static func buildWavHeader(sampleRate: UInt32, dataLength: UInt32) -> Data {
    var wav = Data()
    wav.reserveCapacity(AppleAudioDecoderConstants.wavHeaderSize)
    let riffSize = AppleAudioDecoderConstants.riffOverhead + dataLength
    let byteRate = sampleRate * AppleAudioDecoderConstants.bytesPerSample16
    let blockAlign = UInt16(AppleAudioDecoderConstants.bytesPerSample16)

    wav.append(contentsOf: AppleAudioDecoderConstants.riffId.utf8)
    appendLittleEndian(riffSize, to: &wav)
    wav.append(contentsOf: AppleAudioDecoderConstants.waveId.utf8)
    wav.append(contentsOf: AppleAudioDecoderConstants.fmtId.utf8)
    appendLittleEndian(AppleAudioDecoderConstants.fmtChunkSize, to: &wav)
    appendLittleEndian(AppleAudioDecoderConstants.audioFormatPcm, to: &wav)
    appendLittleEndian(AppleAudioDecoderConstants.monoChannels, to: &wav)
    appendLittleEndian(sampleRate, to: &wav)
    appendLittleEndian(byteRate, to: &wav)
    appendLittleEndian(blockAlign, to: &wav)
    appendLittleEndian(AppleAudioDecoderConstants.bitsPerSample, to: &wav)
    wav.append(contentsOf: AppleAudioDecoderConstants.dataId.utf8)
    appendLittleEndian(dataLength, to: &wav)
    return wav
  }

  private static func appendLittleEndian<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
    var le = value.littleEndian
    withUnsafeBytes(of: &le) { bytes in
      data.append(contentsOf: bytes)
    }
  }
}

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    AppleAudioDecoder.register(messenger: engineBridge.applicationRegistrar.messenger())
  }
}

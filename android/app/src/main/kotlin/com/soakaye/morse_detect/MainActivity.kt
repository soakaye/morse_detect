package com.soakaye.morse_detect

import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.Executors

private object AndroidAudioConstants {
    const val CHANNEL_NAME = "com.soakaye.morse_detect/audio_decoder"
    const val METHOD_DECODE_TO_WAV = "decodeToWav"
    const val ARG_INPUT_PATH = "inputPath"
    const val ARG_OUTPUT_PATH = "outputPath"
    const val ARG_START_SECONDS = "startSeconds"
    const val ARG_DURATION_SECONDS = "durationSeconds"
    const val ERROR_CODE_INVALID_ARGS = "INVALID_ARGUMENTS"
    const val ERROR_CODE_DECODE_FAILED = "DECODE_FAILED"
    const val ERROR_MSG_MISSING_PATHS = "Input and output file paths are required."
    const val ERROR_MSG_NO_AUDIO_TRACK = "No audio track found in the input media file."
    const val ERROR_MSG_FILE_TOO_LARGE = "Decoded audio exceeds the 4 GB WAV file limit."
    const val AUDIO_MIME_PREFIX = "audio/"
    const val RIFF_ID = "RIFF"
    const val WAVE_ID = "WAVE"
    const val FMT_ID = "fmt "
    const val DATA_ID = "data"
    const val WAV_HEADER_SIZE = 44
    const val RIFF_OVERHEAD = 36
    const val MAX_WAV_DATA_BYTES = 0xFFFFFFFFL - 36L
    const val FMT_CHUNK_SIZE = 16
    const val AUDIO_FORMAT_PCM: Short = 1
    const val MONO_CHANNELS: Short = 1
    const val BITS_PER_SAMPLE: Short = 16
    const val BYTES_PER_SAMPLE_16 = 2
    const val DEFAULT_SAMPLE_RATE = 44100
    const val DEFAULT_CHANNEL_COUNT = 1
    const val CODEC_TIMEOUT_US = 10000L
    const val MICROSECONDS_PER_SECOND = 1_000_000.0
    const val INT_ONE = 1
    const val INT_ZERO_LONG = 0L
    const val SHORT_MIN_INT = -32768
    const val SHORT_MAX_INT = 32767
}

class MainActivity : FlutterActivity() {
    private val decodeExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            AndroidAudioConstants.CHANNEL_NAME
        ).setMethodCallHandler { call: MethodCall, result: MethodChannel.Result ->
            if (call.method != AndroidAudioConstants.METHOD_DECODE_TO_WAV) {
                result.notImplemented()
                return@setMethodCallHandler
            }

            val inputPath = call.argument<String>(AndroidAudioConstants.ARG_INPUT_PATH)
            val outputPath = call.argument<String>(AndroidAudioConstants.ARG_OUTPUT_PATH)
            val startSeconds = call.argument<Double>(AndroidAudioConstants.ARG_START_SECONDS)
            val durationSeconds = call.argument<Double>(AndroidAudioConstants.ARG_DURATION_SECONDS)

            if (inputPath.isNullOrEmpty() || outputPath.isNullOrEmpty()) {
                result.error(
                    AndroidAudioConstants.ERROR_CODE_INVALID_ARGS,
                    AndroidAudioConstants.ERROR_MSG_MISSING_PATHS,
                    null
                )
                return@setMethodCallHandler
            }

            decodeExecutor.execute {
                try {
                    decodeAudioToMonoWav(
                        inputPath = inputPath,
                        outputPath = outputPath,
                        startSeconds = startSeconds,
                        durationSeconds = durationSeconds
                    )
                    mainHandler.post { result.success(null) }
                } catch (error: Exception) {
                    val message = error.message ?: error.toString()
                    mainHandler.post {
                        result.error(
                            AndroidAudioConstants.ERROR_CODE_DECODE_FAILED,
                            message,
                            null
                        )
                    }
                }
            }
        }
    }

    override fun onDestroy() {
        decodeExecutor.shutdown()
        super.onDestroy()
    }

    private fun decodeAudioToMonoWav(
        inputPath: String,
        outputPath: String,
        startSeconds: Double?,
        durationSeconds: Double?
    ) {
        val extractor = MediaExtractor()
        var codec: MediaCodec? = null
        var codecStarted = false
        var raf: RandomAccessFile? = null
        var succeeded = false
        val outFile = File(outputPath)
        try {
            extractor.setDataSource(inputPath)
            var audioTrackIndex = -AndroidAudioConstants.INT_ONE
            var selectedFormat: MediaFormat? = null
            var selectedMime = ""

            for (trackIndex in 0 until extractor.trackCount) {
                val format = extractor.getTrackFormat(trackIndex)
                val mime = format.getString(MediaFormat.KEY_MIME) ?: ""
                if (mime.startsWith(AndroidAudioConstants.AUDIO_MIME_PREFIX)) {
                    audioTrackIndex = trackIndex
                    selectedFormat = format
                    selectedMime = mime
                    break
                }
            }

            if (audioTrackIndex < 0 || selectedFormat == null) {
                throw IllegalArgumentException(AndroidAudioConstants.ERROR_MSG_NO_AUDIO_TRACK)
            }

            extractor.selectTrack(audioTrackIndex)
            var sampleRate = if (selectedFormat.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                selectedFormat.getInteger(MediaFormat.KEY_SAMPLE_RATE)
            } else {
                AndroidAudioConstants.DEFAULT_SAMPLE_RATE
            }
            var channelCount = if (selectedFormat.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                selectedFormat.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
            } else {
                AndroidAudioConstants.DEFAULT_CHANNEL_COUNT
            }

            val startUs = if (startSeconds != null && startSeconds > 0.0) {
                (startSeconds * AndroidAudioConstants.MICROSECONDS_PER_SECOND).toLong()
            } else {
                AndroidAudioConstants.INT_ZERO_LONG
            }
            val endUs = if (durationSeconds != null && durationSeconds > 0.0) {
                startUs + (durationSeconds * AndroidAudioConstants.MICROSECONDS_PER_SECOND).toLong()
            } else {
                Long.MAX_VALUE
            }

            if (startUs > AndroidAudioConstants.INT_ZERO_LONG) {
                extractor.seekTo(startUs, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)
            }

            codec = MediaCodec.createDecoderByType(selectedMime)
            codec.configure(selectedFormat, null, null, 0)
            codec.start()
            codecStarted = true

            raf = RandomAccessFile(outFile, "rw")
            raf.setLength(0L)
            raf.write(ByteArray(AndroidAudioConstants.WAV_HEADER_SIZE))
            var totalDataBytes = 0L

            val bufferInfo = MediaCodec.BufferInfo()
            var inputDone = false
            var outputDone = false

            while (!outputDone) {
                if (!inputDone) {
                    val inputIndex = codec.dequeueInputBuffer(AndroidAudioConstants.CODEC_TIMEOUT_US)
                    if (inputIndex >= 0) {
                        val inputBuffer = codec.getInputBuffer(inputIndex)
                        if (inputBuffer != null) {
                            val sampleSize = extractor.readSampleData(inputBuffer, 0)
                            val sampleTimeUs = extractor.sampleTime
                            if (sampleSize < 0 || sampleTimeUs > endUs) {
                                codec.queueInputBuffer(
                                    inputIndex,
                                    0,
                                    0,
                                    AndroidAudioConstants.INT_ZERO_LONG,
                                    MediaCodec.BUFFER_FLAG_END_OF_STREAM
                                )
                                inputDone = true
                            } else {
                                codec.queueInputBuffer(inputIndex, 0, sampleSize, sampleTimeUs, 0)
                                extractor.advance()
                            }
                        }
                    }
                }

                val outputIndex = codec.dequeueOutputBuffer(
                    bufferInfo,
                    AndroidAudioConstants.CODEC_TIMEOUT_US
                )
                when {
                    outputIndex == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                        val outFormat = codec.outputFormat
                        if (outFormat.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                            sampleRate = outFormat.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                        }
                        if (outFormat.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                            channelCount = outFormat.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                        }
                    }
                    outputIndex >= 0 -> {
                        val outBuffer = codec.getOutputBuffer(outputIndex)
                        if (outBuffer != null && bufferInfo.size > 0) {
                            val ptsUs = bufferInfo.presentationTimeUs
                            if (ptsUs >= startUs && ptsUs <= endUs) {
                                val chunk = ByteArray(bufferInfo.size)
                                outBuffer.position(bufferInfo.offset)
                                outBuffer.get(chunk)
                                val monoChunk = downmixToMonoPcm16(chunk, channelCount)
                                val nextTotal = totalDataBytes + monoChunk.size
                                if (nextTotal > AndroidAudioConstants.MAX_WAV_DATA_BYTES) {
                                    throw IllegalStateException(AndroidAudioConstants.ERROR_MSG_FILE_TOO_LARGE)
                                }
                                raf.write(monoChunk)
                                totalDataBytes = nextTotal
                            }
                        }
                        codec.releaseOutputBuffer(outputIndex, false)
                        if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                            outputDone = true
                        }
                    }
                }
            }

            raf.seek(0L)
            raf.write(buildWavHeader(sampleRate, totalDataBytes.toInt()))
            succeeded = true
        } finally {
            runCatching { raf?.close() }
            if (!succeeded) {
                runCatching { outFile.delete() }
            }
            if (codecStarted) {
                runCatching { codec?.stop() }
            }
            runCatching { codec?.release() }
            runCatching { extractor.release() }
        }
    }

    private fun downmixToMonoPcm16(
        pcmBytes: ByteArray,
        channels: Int
    ): ByteArray {
        if (channels <= AndroidAudioConstants.INT_ONE) {
            return pcmBytes
        }
        val shorts = ByteBuffer.wrap(pcmBytes).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer()
        val frameCount = shorts.remaining() / channels
        val monoBuffer = ByteBuffer.allocate(frameCount * AndroidAudioConstants.BYTES_PER_SAMPLE_16)
            .order(ByteOrder.LITTLE_ENDIAN)
        for (frameIndex in 0 until frameCount) {
            var sum = 0
            for (ch in 0 until channels) {
                sum += shorts.get(frameIndex * channels + ch).toInt()
            }
            val averaged = (sum / channels).coerceIn(
                AndroidAudioConstants.SHORT_MIN_INT,
                AndroidAudioConstants.SHORT_MAX_INT
            )
            monoBuffer.putShort(averaged.toShort())
        }
        return monoBuffer.array()
    }

    private fun buildWavHeader(sampleRate: Int, pcmDataSize: Int): ByteArray {
        val header = ByteBuffer.allocate(AndroidAudioConstants.WAV_HEADER_SIZE)
            .order(ByteOrder.LITTLE_ENDIAN)
        val byteRate = sampleRate * AndroidAudioConstants.BYTES_PER_SAMPLE_16
        val blockAlign: Short = AndroidAudioConstants.BYTES_PER_SAMPLE_16.toShort()

        header.put(AndroidAudioConstants.RIFF_ID.toByteArray(Charsets.US_ASCII))
        header.putInt(AndroidAudioConstants.RIFF_OVERHEAD + pcmDataSize)
        header.put(AndroidAudioConstants.WAVE_ID.toByteArray(Charsets.US_ASCII))
        header.put(AndroidAudioConstants.FMT_ID.toByteArray(Charsets.US_ASCII))
        header.putInt(AndroidAudioConstants.FMT_CHUNK_SIZE)
        header.putShort(AndroidAudioConstants.AUDIO_FORMAT_PCM)
        header.putShort(AndroidAudioConstants.MONO_CHANNELS)
        header.putInt(sampleRate)
        header.putInt(byteRate)
        header.putShort(blockAlign)
        header.putShort(AndroidAudioConstants.BITS_PER_SAMPLE)
        header.put(AndroidAudioConstants.DATA_ID.toByteArray(Charsets.US_ASCII))
        header.putInt(pcmDataSize)
        return header.array()
    }
}

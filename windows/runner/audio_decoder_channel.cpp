#include "audio_decoder_channel.h"

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <mfapi.h>
#include <mfidl.h>
#include <mfreadwrite.h>
#include <objbase.h>
#include <propvarutil.h>
#include <windows.h>

#include <algorithm>
#include <cstdint>
#include <fstream>
#include <memory>
#include <optional>
#include <string>
#include <thread>
#include <vector>

namespace {

constexpr char kChannelName[] = "com.soakaye.morse_detect/audio_decoder";
constexpr char kMethodDecodeToWav[] = "decodeToWav";
constexpr char kArgInputPath[] = "inputPath";
constexpr char kArgOutputPath[] = "outputPath";
constexpr char kArgStartSeconds[] = "startSeconds";
constexpr char kArgDurationSeconds[] = "durationSeconds";
constexpr char kErrorInvalidArgs[] = "INVALID_ARGUMENTS";
constexpr char kErrorDecodeFailed[] = "DECODE_FAILED";
constexpr char kErrorMsgMissingPaths[] = "Input and output file paths are required.";
constexpr char kErrorMsgMfStartup[] = "Failed to initialize Windows Media Foundation.";
constexpr char kErrorMsgOpenSource[] = "Failed to open audio file with Media Foundation.";
constexpr char kErrorMsgConfigurePcm[] = "Failed to configure PCM audio output type.";
constexpr char kErrorMsgWriteWav[] = "Failed to write decoded WAV output file.";
constexpr char kErrorMsgFileTooLarge[] = "Decoded audio exceeds the 4 GB WAV file limit.";

constexpr char kRiffId[] = "RIFF";
constexpr char kWaveId[] = "WAVE";
constexpr char kFmtId[] = "fmt ";
constexpr char kDataId[] = "data";
constexpr std::size_t kFourCcLength = 4;
constexpr std::size_t kWavHeaderSize = 44;
constexpr uint32_t kRiffOverheadBytes = 36;
constexpr uint64_t kMaxWavDataBytes = UINT32_MAX - kRiffOverheadBytes;
constexpr uint32_t kFmtChunkSize = 16;
constexpr uint16_t kAudioFormatPcm = 1;
constexpr uint16_t kMonoChannels = 1;
constexpr uint16_t kBitsPerSample16 = 16;
constexpr uint32_t kBytesPerSample16 = 2;
constexpr uint32_t kDefaultSampleRate = 44100;
constexpr double kHundredNanoSecondsPerSecond = 10000000.0;
constexpr int kPcm16Min = -32768;
constexpr int kPcm16Max = 32767;

std::wstring Utf8ToWide(const std::string& input) {
  if (input.empty()) {
    return L"";
  }
  const int size_needed = MultiByteToWideChar(
      CP_UTF8, 0, input.c_str(), static_cast<int>(input.size()), nullptr, 0);
  std::wstring wide(static_cast<std::size_t>(size_needed), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, input.c_str(), static_cast<int>(input.size()),
                      wide.data(), size_needed);
  return wide;
}

template <typename T>
void WriteLittleEndian(std::ofstream& out, T value) {
  out.write(reinterpret_cast<const char*>(&value), sizeof(T));
}

bool WriteWavHeader(std::ofstream& out,
                    uint32_t sample_rate,
                    uint32_t data_bytes) {
  const uint32_t riff_size = kRiffOverheadBytes + data_bytes;
  const uint32_t byte_rate = sample_rate * kBytesPerSample16;
  const uint16_t block_align = static_cast<uint16_t>(kBytesPerSample16);

  out.seekp(0, std::ios::beg);
  out.write(kRiffId, kFourCcLength);
  WriteLittleEndian(out, riff_size);
  out.write(kWaveId, kFourCcLength);
  out.write(kFmtId, kFourCcLength);
  WriteLittleEndian(out, kFmtChunkSize);
  WriteLittleEndian(out, kAudioFormatPcm);
  WriteLittleEndian(out, kMonoChannels);
  WriteLittleEndian(out, sample_rate);
  WriteLittleEndian(out, byte_rate);
  WriteLittleEndian(out, block_align);
  WriteLittleEndian(out, kBitsPerSample16);
  out.write(kDataId, kFourCcLength);
  WriteLittleEndian(out, data_bytes);
  return out.good();
}

std::optional<std::string> DecodeWithMediaFoundation(
    const std::string& input_path,
    const std::string& output_path,
    std::optional<double> start_seconds,
    std::optional<double> duration_seconds) {
  const HRESULT com_hr = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
  const bool com_initialized = SUCCEEDED(com_hr);

  HRESULT hr = MFStartup(MF_VERSION);
  if (FAILED(hr)) {
    if (com_initialized) {
      CoUninitialize();
    }
    return std::string(kErrorMsgMfStartup);
  }

  IMFSourceReader* reader = nullptr;
  IMFMediaType* partial_type = nullptr;
  IMFMediaType* actual_type = nullptr;
  std::optional<std::string> error_message;
  const std::wstring wide_output = Utf8ToWide(output_path);
  bool wrote_file = false;

  do {
    const std::wstring wide_input = Utf8ToWide(input_path);
    hr = MFCreateSourceReaderFromURL(wide_input.c_str(), nullptr, &reader);
    if (FAILED(hr) || reader == nullptr) {
      error_message = std::string(kErrorMsgOpenSource);
      break;
    }

    reader->SetStreamSelection(
        static_cast<DWORD>(MF_SOURCE_READER_ALL_STREAMS), FALSE);
    reader->SetStreamSelection(
        static_cast<DWORD>(MF_SOURCE_READER_FIRST_AUDIO_STREAM), TRUE);

    hr = MFCreateMediaType(&partial_type);
    if (FAILED(hr) || partial_type == nullptr) {
      error_message = std::string(kErrorMsgConfigurePcm);
      break;
    }
    partial_type->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Audio);
    partial_type->SetGUID(MF_MT_SUBTYPE, MFAudioFormat_PCM);
    partial_type->SetUINT32(MF_MT_AUDIO_BITS_PER_SAMPLE, kBitsPerSample16);

    hr = reader->SetCurrentMediaType(
        static_cast<DWORD>(MF_SOURCE_READER_FIRST_AUDIO_STREAM), nullptr,
        partial_type);
    if (FAILED(hr)) {
      error_message = std::string(kErrorMsgConfigurePcm);
      break;
    }

    hr = reader->GetCurrentMediaType(
        static_cast<DWORD>(MF_SOURCE_READER_FIRST_AUDIO_STREAM), &actual_type);
    uint32_t sample_rate = kDefaultSampleRate;
    uint32_t channels = kMonoChannels;
    if (SUCCEEDED(hr) && actual_type != nullptr) {
      actual_type->GetUINT32(MF_MT_AUDIO_SAMPLES_PER_SECOND, &sample_rate);
      actual_type->GetUINT32(MF_MT_AUDIO_NUM_CHANNELS, &channels);
    }
    if (channels == 0) {
      channels = kMonoChannels;
    }

    const int64_t start_hns =
        (start_seconds.has_value() && start_seconds.value() > 0.0)
            ? static_cast<int64_t>(start_seconds.value() *
                                   kHundredNanoSecondsPerSecond)
            : 0;
    const bool has_end =
        duration_seconds.has_value() && duration_seconds.value() > 0.0;
    const int64_t end_hns =
        has_end ? start_hns + static_cast<int64_t>(duration_seconds.value() *
                                                   kHundredNanoSecondsPerSecond)
                : 0;

    if (start_hns > 0) {
      PROPVARIANT seek_pos;
      PropVariantInit(&seek_pos);
      seek_pos.vt = VT_I8;
      seek_pos.hVal.QuadPart = start_hns;
      reader->SetCurrentPosition(GUID_NULL, seek_pos);
      PropVariantClear(&seek_pos);
    }

    std::ofstream out(wide_output, std::ios::binary | std::ios::trunc);
    if (!out.is_open()) {
      error_message = std::string(kErrorMsgWriteWav);
      break;
    }
    const char placeholder_header[kWavHeaderSize] = {};
    out.write(placeholder_header, kWavHeaderSize);
    uint64_t total_data_bytes = 0;

    std::vector<int16_t> chunk_samples;
    while (true) {
      DWORD flags = 0;
      LONGLONG timestamp_hns = 0;
      IMFSample* sample = nullptr;
      hr = reader->ReadSample(
          static_cast<DWORD>(MF_SOURCE_READER_FIRST_AUDIO_STREAM), 0, nullptr,
          &flags, &timestamp_hns, &sample);
      if (FAILED(hr) || (flags & MF_SOURCE_READERF_ENDOFSTREAM) != 0) {
        if (sample != nullptr) {
          sample->Release();
        }
        break;
      }

      if (sample != nullptr) {
        if (!has_end || timestamp_hns <= end_hns) {
          IMFMediaBuffer* buffer = nullptr;
          if (SUCCEEDED(sample->ConvertToContiguousBuffer(&buffer)) &&
              buffer != nullptr) {
            BYTE* raw_bytes = nullptr;
            DWORD byte_len = 0;
            if (SUCCEEDED(buffer->Lock(&raw_bytes, nullptr, &byte_len)) &&
                raw_bytes != nullptr) {
              const auto* pcm = reinterpret_cast<const int16_t*>(raw_bytes);
              const std::size_t total_samples = byte_len / kBytesPerSample16;
              const std::size_t frame_count = total_samples / channels;
              chunk_samples.clear();
              chunk_samples.reserve(frame_count);
              for (std::size_t f = 0; f < frame_count; ++f) {
                int sum = 0;
                for (uint32_t c = 0; c < channels; ++c) {
                  sum += static_cast<int>(pcm[f * channels + c]);
                }
                const int avg = std::clamp(sum / static_cast<int>(channels),
                                           kPcm16Min, kPcm16Max);
                chunk_samples.push_back(static_cast<int16_t>(avg));
              }
              const uint64_t chunk_bytes =
                  static_cast<uint64_t>(chunk_samples.size()) *
                  kBytesPerSample16;
              if (total_data_bytes + chunk_bytes > kMaxWavDataBytes) {
                buffer->Unlock();
                buffer->Release();
                sample->Release();
                error_message = std::string(kErrorMsgFileTooLarge);
                break;
              }
              if (chunk_bytes > 0) {
                out.write(reinterpret_cast<const char*>(chunk_samples.data()),
                          static_cast<std::streamsize>(chunk_bytes));
                total_data_bytes += chunk_bytes;
              }
              buffer->Unlock();
            }
            buffer->Release();
          }
        }
        sample->Release();
        if (error_message.has_value() || (has_end && timestamp_hns > end_hns)) {
          break;
        }
      }
    }

    if (!error_message.has_value()) {
      if (!WriteWavHeader(out, sample_rate,
                          static_cast<uint32_t>(total_data_bytes))) {
        error_message = std::string(kErrorMsgWriteWav);
      } else {
        wrote_file = true;
      }
    }
  } while (false);

  if (!wrote_file) {
    DeleteFileW(wide_output.c_str());
  }
  if (actual_type != nullptr) {
    actual_type->Release();
  }
  if (partial_type != nullptr) {
    partial_type->Release();
  }
  if (reader != nullptr) {
    reader->Release();
  }
  MFShutdown();
  if (com_initialized) {
    CoUninitialize();
  }
  return error_message;
}

}  // namespace

std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
RegisterAudioDecoderChannel(flutter::BinaryMessenger* messenger) {
  auto channel =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          messenger, kChannelName, &flutter::StandardMethodCodec::GetInstance());

  channel->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
             result) {
        if (call.method_name() != kMethodDecodeToWav) {
          result->NotImplemented();
          return;
        }
        const auto* args =
            std::get_if<flutter::EncodableMap>(call.arguments());
        if (args == nullptr) {
          result->Error(kErrorInvalidArgs, kErrorMsgMissingPaths);
          return;
        }

        auto get_string = [&](const char* key) -> std::string {
          const auto it = args->find(flutter::EncodableValue(key));
          if (it != args->end()) {
            if (const auto* val = std::get_if<std::string>(&it->second)) {
              return *val;
            }
          }
          return "";
        };

        auto get_double = [&](const char* key) -> std::optional<double> {
          const auto it = args->find(flutter::EncodableValue(key));
          if (it != args->end()) {
            if (const auto* val = std::get_if<double>(&it->second)) {
              return *val;
            }
          }
          return std::nullopt;
        };

        const std::string input_path = get_string(kArgInputPath);
        const std::string output_path = get_string(kArgOutputPath);
        if (input_path.empty() || output_path.empty()) {
          result->Error(kErrorInvalidArgs, kErrorMsgMissingPaths);
          return;
        }

        const std::optional<double> start_sec = get_double(kArgStartSeconds);
        const std::optional<double> dur_sec = get_double(kArgDurationSeconds);
        auto shared_result = std::shared_ptr<
            flutter::MethodResult<flutter::EncodableValue>>(std::move(result));

        // Run Media Foundation decoding off the UI thread so large files
        // never freeze the Windows message loop.
        std::thread([input_path, output_path, start_sec, dur_sec,
                     shared_result]() {
          const auto error = DecodeWithMediaFoundation(
              input_path, output_path, start_sec, dur_sec);
          if (error.has_value()) {
            shared_result->Error(kErrorDecodeFailed, error.value());
          } else {
            shared_result->Success();
          }
        }).detach();
      });

  return channel;
}

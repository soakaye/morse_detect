#ifndef RUNNER_AUDIO_DECODER_CHANNEL_H_
#define RUNNER_AUDIO_DECODER_CHANNEL_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>

#include <memory>

// Registers the Windows Media Foundation audio decoder MethodChannel and
// returns ownership so the host window manages its lifetime.
std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
RegisterAudioDecoderChannel(flutter::BinaryMessenger* messenger);

#endif  // RUNNER_AUDIO_DECODER_CHANNEL_H_

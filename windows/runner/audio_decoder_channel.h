#ifndef RUNNER_AUDIO_DECODER_CHANNEL_H_
#define RUNNER_AUDIO_DECODER_CHANNEL_H_

#include <flutter/binary_messenger.h>

// Registers the Windows Media Foundation audio decoder MethodChannel.
void RegisterAudioDecoderChannel(flutter::BinaryMessenger* messenger);

#endif  // RUNNER_AUDIO_DECODER_CHANNEL_H_

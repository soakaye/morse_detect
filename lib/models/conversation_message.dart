import 'dart:typed_data';

import 'abbreviation_transform_result.dart';
import 'analysis_result.dart';
import 'encoded_morse_sequence.dart';
import 'morse_language.dart';
import 'translation_language.dart';
import 'translation_models.dart';

/// Indicates whether a conversation entry was received or transmitted.
enum MessageDirection {
  /// Decoded from incoming microphone or audio file signal.
  received,

  /// Composed and transmitted by the user.
  sent,
}

/// Identifies the input source of a received message.
enum ReceiveSource {
  /// Captured from the device microphone.
  microphone,

  /// Loaded from an audio file.
  audioFile,

  /// Loaded from a built-in or bundled demo sample (debug builds).
  demo,
}

/// Single message bubble displayed in the Conversation (QSO) timeline.
class ConversationMessage {
  /// Creates a [ConversationMessage].
  const ConversationMessage({
    required this.id,
    required this.direction,
    required this.language,
    required this.timestamp,
    required this.morsePattern,
    required this.rawText,
    required this.expandedSentence,
    required this.annotations,
    this.wavBytes,
    this.replayPulses = const <TransmitPulse>[],
    this.replayDurationSec = 0.0,
    this.source,
    this.analysisResult,
    this.analysisBlockIndex = 0,
    this.translatedText,
    this.translatedLanguage,
    this.translationEngine,
    this.isTranslating = false,
    this.translationError,
    this.originalInputText,
  });

  /// Unique message identifier.
  final String id;

  /// Received or sent direction.
  final MessageDirection direction;

  /// Language mode active when the message was processed.
  final MorseLanguage language;

  /// Timestamp when the message was added.
  final DateTime timestamp;

  /// Dot/dash Morse sequence for the message.
  final String morsePattern;

  /// Decoded CW text (RX) or encoded CW text (TX).
  final String rawText;

  /// Expanded readable sentence (RX) or original/translated CW sentence (TX).
  final String expandedSentence;

  /// Matched abbreviation annotations.
  final List<AbbreviationMatch> annotations;

  /// Associated WAV audio bytes for replay.
  final Uint8List? wavBytes;

  /// Window-relative tone pulse intervals used to flash the lamp on replay.
  final List<TransmitPulse> replayPulses;

  /// Total duration of [wavBytes] in seconds for replay progress and lamp sync.
  final double replayDurationSec;

  /// Input source for received messages (null for sent messages).
  final ReceiveSource? source;

  /// Full waveform analysis result for inspecting RX audio in the Analyze tab.
  final AnalysisResult? analysisResult;

  /// Zero-based block index inside [analysisResult] associated with this bubble.
  final int analysisBlockIndex;

  /// Translated message text shown for received messages.
  final String? translatedText;

  /// Target language of [translatedText].
  final TranslationLanguage? translatedLanguage;

  /// Backend engine that produced the translation.
  final TranslationEngine? translationEngine;

  /// True while an asynchronous translation request is running.
  final bool isTranslating;

  /// Human-readable error message when translation failed.
  final String? translationError;

  /// Original user-entered text before translating for TX.
  final String? originalInputText;

  /// Returns a copy with updated translation or metadata fields.
  ConversationMessage copyWith({
    String? translatedText,
    TranslationLanguage? translatedLanguage,
    TranslationEngine? translationEngine,
    bool? isTranslating,
    String? translationError,
    bool clearTranslationError = false,
    String? originalInputText,
  }) {
    return ConversationMessage(
      id: id,
      direction: direction,
      language: language,
      timestamp: timestamp,
      morsePattern: morsePattern,
      rawText: rawText,
      expandedSentence: expandedSentence,
      annotations: annotations,
      wavBytes: wavBytes,
      replayPulses: replayPulses,
      replayDurationSec: replayDurationSec,
      source: source,
      analysisResult: analysisResult,
      analysisBlockIndex: analysisBlockIndex,
      translatedText: translatedText ?? this.translatedText,
      translatedLanguage: translatedLanguage ?? this.translatedLanguage,
      translationEngine: translationEngine ?? this.translationEngine,
      isTranslating: isTranslating ?? this.isTranslating,
      translationError: clearTranslationError
          ? null
          : (translationError ?? this.translationError),
      originalInputText: originalInputText ?? this.originalInputText,
    );
  }
}

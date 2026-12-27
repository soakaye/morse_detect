import '../constants/morse_tables.dart';
import '../constants/ui_strings.dart';

/// Represents a single detected Morse tone-ON pulse and its classification.
class PulseEvent {
  /// Creates a [PulseEvent].
  const PulseEvent({
    required this.index,
    required this.startSec,
    required this.endSec,
    required this.durationMs,
    required this.gapBeforeMs,
    required this.symbol,
    required this.groupIndex,
    required this.startsNewWord,
  });

  /// Zero-based sequential pulse index.
  final int index;

  /// Pulse start timestamp in seconds on the track timeline.
  final double startSec;

  /// Pulse end timestamp in seconds on the track timeline.
  final double endSec;

  /// Pulse duration in milliseconds.
  final double durationMs;

  /// Preceding silent gap duration in milliseconds.
  final double gapBeforeMs;

  /// Classified Morse symbol ([MorseTables.dotSymbol] or [MorseTables.dashSymbol]).
  final String symbol;

  /// Character group index to which this pulse belongs.
  final int groupIndex;

  /// Whether a word boundary precedes this pulse.
  final bool startsNewWord;

  /// Returns true when this pulse is classified as a dash.
  bool get isDash => symbol == MorseTables.dashSymbol;

  /// Serializes this pulse to a JSON-compatible map.
  Map<String, Object> toJson() {
    return <String, Object>{
      UiStrings.jsonKeyPulseStartSec: startSec,
      UiStrings.jsonKeyPulseEndSec: endSec,
      UiStrings.jsonKeyPulseDurationMs: durationMs,
      UiStrings.jsonKeyPulseGapMs: gapBeforeMs,
      UiStrings.jsonKeyPulseSymbol: symbol,
      UiStrings.jsonKeyPulseGroupIndex: groupIndex,
    };
  }
}

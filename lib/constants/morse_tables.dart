/// International and Japanese Wabun Morse lookup tables and symbol constants.
///
/// Japanese katakana values in this file represent domain output data required
/// for Wabun Morse decoding and are isolated exclusively within this module.
abstract final class MorseTables {
  /// Core Morse code symbol tokens.
  static const String dotSymbol = '.';
  static const String dashSymbol = '-';
  static const String unknownSymbol = '?';
  static const String charSeparator = ' ';
  static const String groupDisplaySeparator = '  ';
  static const String wordDisplaySeparator = ' / ';
  static const String dotVisualSymbol = '·';
  static const String dashVisualSymbol = '—';

  /// Wabun diacritic modifier marks (dakuten and handakuten).
  static const String dakutenMark = '゛';
  static const String handakutenMark = '゜';

  /// International Morse code lookup map (ITU-R M.1677-1).
  static const Map<String, String> intlMorseMap = <String, String>{
    '.-': 'A',
    '-...': 'B',
    '-.-.': 'C',
    '-..': 'D',
    '.': 'E',
    '..-.': 'F',
    '--.': 'G',
    '....': 'H',
    '..': 'I',
    '.---': 'J',
    '-.-': 'K',
    '.-..': 'L',
    '--': 'M',
    '-.': 'N',
    '---': 'O',
    '.--.': 'P',
    '--.-': 'Q',
    '.-.': 'R',
    '...': 'S',
    '-': 'T',
    '..-': 'U',
    '...-': 'V',
    '.--': 'W',
    '-..-': 'X',
    '-.--': 'Y',
    '--..': 'Z',
    '-----': '0',
    '.----': '1',
    '..---': '2',
    '...--': '3',
    '....-': '4',
    '.....': '5',
    '-....': '6',
    '--...': '7',
    '---..': '8',
    '----.': '9',
    '-..-.': '/',
    '.-.-.-': '.',
    '--..--': ',',
    '..--..': '?',
    '-....-': '-',
    '-.--.': '(',
    '-.--.-': ')',
    '.--.-.': '@',
    '---...': ':',
    '-...-': '=',
    '.-.-.': '+',
  };

  /// Japanese Wabun Morse code lookup map (katakana, diacritics, punctuation).
  static const Map<String, String> wabunMorseMap = <String, String>{
    '.-': 'イ', // I
    '.-.-': 'ロ', // RO
    '-...': 'ハ', // HA
    '-.-.': 'ニ', // NI
    '-..': 'ホ', // HO
    '.': 'ヘ', // HE
    '..-..': 'ト', // TO
    '..-.': 'チ', // CHI
    '--.': 'リ', // RI
    '....': 'ヌ', // NU
    '-.--.': 'ル', // RU
    '.---': 'ヲ', // WO
    '-.-': 'ワ', // WA
    '.-..': 'カ', // KA
    '--': 'ヨ', // YO
    '-.': 'タ', // TA
    '---': 'レ', // RE
    '---.': 'ソ', // SO
    '.--.': 'ツ', // TSU
    '--.-': 'ネ', // NE
    '.-.': 'ナ', // NA
    '...': 'ラ', // RA
    '-': 'ム', // MU
    '..-': 'ウ', // U
    '.-..-': 'ヰ', // WI
    '..--': 'ノ', // NO
    '.-...': 'オ', // O
    '...-': 'ク', // KU
    '.--': 'ヤ', // YA
    '-..-': 'マ', // MA
    '-.--': 'ケ', // KE
    '--..': 'フ', // FU
    '----': 'コ', // KO
    '-.---': 'エ', // E
    '.-.--': 'テ', // TE
    '--.--': 'ア', // A
    '-.-.-': 'サ', // SA
    '-.-..': 'キ', // KI
    '-..--': 'ユ', // YU
    '-...-': 'メ', // ME
    '..-.-': 'ミ', // MI
    '--.-.': 'シ', // SHI
    '.--..': 'ヱ', // WE
    '--..-': 'ヒ', // HI
    '-..-.': 'モ', // MO
    '.---.': 'セ', // SE
    '---.-': 'ス', // SU
    '.-.-.': 'ン', // N
    '..': '゛', // Dakuten (voiced sound mark)
    '..--.': '゜', // Handakuten (semi-voiced sound mark)
    '.--.-': 'ー', // Chouonpu (prolonged sound mark)
    '.-.-.-': '、', // Ideographic comma
    '.-.-..': '。', // Ideographic full stop
    '-----': '0',
    '.----': '1',
    '..---': '2',
    '...--': '3',
    '....-': '4',
    '.....': '5',
    '-....': '6',
    '--...': '7',
    '---..': '8',
    '----.': '9',
  };

  /// Dakuten composition table mapping base katakana to voiced katakana.
  static const Map<String, String> dakutenCompositionMap = <String, String>{
    'カ': 'ガ', // KA -> GA
    'キ': 'ギ', // KI -> GI
    'ク': 'グ', // KU -> GU
    'ケ': 'ゲ', // KE -> GE
    'コ': 'ゴ', // KO -> GO
    'サ': 'ザ', // SA -> ZA
    'シ': 'ジ', // SHI -> JI
    'ス': 'ズ', // SU -> ZU
    'セ': 'ゼ', // SE -> ZE
    'ソ': 'ゾ', // SO -> ZO
    'タ': 'ダ', // TA -> DA
    'チ': 'ヂ', // CHI -> JI
    'ツ': 'ヅ', // TSU -> ZU
    'テ': 'デ', // TE -> DE
    'ト': 'ド', // TO -> DO
    'ハ': 'バ', // HA -> BA
    'ヒ': 'ビ', // HI -> BI
    'フ': 'ブ', // FU -> BU
    'ヘ': 'ベ', // HE -> BE
    'ホ': 'ボ', // HO -> BO
    'ウ': 'ヴ', // U -> VU
    'ワ': 'ヷ', // WA -> VA
    'ヰ': 'ヸ', // WI -> VI
    'ヱ': 'ヹ', // WE -> VE
    'ヲ': 'ヺ', // WO -> VO
  };

  /// Handakuten composition table mapping base katakana to semi-voiced kana.
  static const Map<String, String> handakutenCompositionMap = <String, String>{
    'ハ': 'パ', // HA -> PA
    'ヒ': 'ピ', // HI -> PI
    'フ': 'プ', // FU -> PU
    'ヘ': 'ペ', // HE -> PE
    'ホ': 'ポ', // HO -> PO
  };

  /// Hiragana Unicode block bounds and offset to Katakana.
  static const int hiraganaStartCodeUnit = 0x3041;
  static const int hiraganaEndCodeUnit = 0x3096;
  static const int hiraganaToKatakanaOffset = 0x0060;

  /// Normalizes small katakana characters to full-size Wabun equivalents.
  static const Map<String, String> smallKanaNormalizationMap = <String, String>{
    'ァ': 'ア', // Small A -> A
    'ィ': 'イ', // Small I -> I
    'ゥ': 'ウ', // Small U -> U
    'ェ': 'エ', // Small E -> E
    'ォ': 'オ', // Small O -> O
    'ッ': 'ツ', // Small TSU -> TSU
    'ャ': 'ヤ', // Small YA -> YA
    'ュ': 'ユ', // Small YU -> YU
    'ョ': 'ヨ', // Small YO -> YO
    'ヮ': 'ワ', // Small WA -> WA
  };

  /// Whitespace split regex pattern for tokenization.
  static const String whitespaceSplitPattern = r'\s+';

  /// Leading and trailing punctuation pattern for English token matching.
  static const String tokenEdgePunctuationPattern =
      r'^([^A-Za-z0-9]*)([A-Za-z0-9/]+)([^A-Za-z0-9]*)$';

  /// Regex pattern matching ASCII alphanumeric word characters.
  static const String asciiWordCharPattern = r'[A-Za-z0-9]';

  /// Regex escape pattern for building safe phrase matchers.
  static const String regexEscapePattern = r'[.*+?^${}()|[\]\\]';

  /// Comma separator for alias lists in the abbreviation editor.
  static const String aliasSeparator = ',';

  /// Comma-space display separator for alias lists.
  static const String aliasDisplaySeparator = ', ';

  /// Regex matching common punctuation separators.
  static const String sentenceBoundaryChar = ' ';

  /// Regex word-boundary assertion token.
  static const String wordBoundaryPattern = r'\b';

  /// Literal backslash escape prefix for regex escaping.
  static const String backslashEscape = r'\';
}

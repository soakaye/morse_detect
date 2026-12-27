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
  static const int katakanaStartCodeUnit = 0x30A1;
  static const int katakanaEndCodeUnit = 0x30FA;
  static const int hiraganaToKatakanaOffset = 0x0060;
  static const int asciiLowerA = 0x61;
  static const int asciiLowerZ = 0x7A;
  static const int asciiCaseOffset = 0x20;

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

  /// Kanji and CJK Unified Ideographs Unicode bounds.
  static const int kanjiStartCodeUnit = 0x4E00;
  static const int kanjiEndCodeUnit = 0x9FFF;
  static const int cjkExtAStartCodeUnit = 0x3400;
  static const int cjkExtAEndCodeUnit = 0x4DBF;
  static const int kanjiIterationMarkCodeUnit = 0x3005;

  /// Core Katakana helper marks for Romaji conversion.
  static const String katakanaProlongedSoundMark = 'ー';
  static const String katakanaSmallTsu = 'ッ';
  static const String katakanaN = 'ン';

  /// Romaji parser character sets and special tokens.
  static const String romajiVowels = 'aeiou';
  static const String romajiSokuonConsonants = 'bcdfghjklmpqrstvwxyz';
  static const String romajiCharN = 'n';
  static const String romajiCharY = 'y';
  static const String romajiCharT = 't';
  static const String romajiCharC = 'c';
  static const String romajiCharH = 'h';
  static const String romajiApostrophe = "'";
  static const String romajiRightQuote = '’';
  static const String romajiHyphen = '-';
  static const String romajiTchPrefix = 'tch';

  /// Expands macron and circumflex long vowels in Hepburn romaji to vowel + hyphen.
  static const Map<String, String> romajiMacronExpansionMap = <String, String>{
    'ā': 'a-',
    'ī': 'i-',
    'ū': 'u-',
    'ē': 'e-',
    'ō': 'o-',
    'â': 'a-',
    'î': 'i-',
    'û': 'u-',
    'ê': 'e-',
    'ô': 'o-',
  };

  /// Maps lowercase Hepburn/Kunrei romaji syllables and punctuation to Katakana.
  static const Map<String, String> romajiToKatakanaMap = <String, String>{
    // 3-letter palatalized and special syllables
    'kya': 'キャ',
    'kyi': 'キィ',
    'kyu': 'キュ',
    'kye': 'キェ',
    'kyo': 'キョ',
    'gya': 'ギャ',
    'gyi': 'ギィ',
    'gyu': 'ギュ',
    'gye': 'ギェ',
    'gyo': 'ギョ',
    'sha': 'シャ',
    'shi': 'シ',
    'shu': 'シュ',
    'she': 'シェ',
    'sho': 'ショ',
    'sya': 'シャ',
    'syi': 'シィ',
    'syu': 'シュ',
    'sye': 'シェ',
    'syo': 'ショ',
    'zha': 'ジャ',
    'zhi': 'ジ',
    'zhu': 'ジュ',
    'zhe': 'ジェ',
    'zho': 'ジョ',
    'jya': 'ジャ',
    'jyi': 'ジィ',
    'jyu': 'ジュ',
    'jye': 'ジェ',
    'jyo': 'ジョ',
    'zya': 'ジャ',
    'zyi': 'ジィ',
    'zyu': 'ジュ',
    'zye': 'ジェ',
    'zyo': 'ジョ',
    'cha': 'チャ',
    'chi': 'チ',
    'chu': 'チュ',
    'che': 'チェ',
    'cho': 'チョ',
    'tya': 'チャ',
    'tyi': 'チィ',
    'tyu': 'チュ',
    'tye': 'チェ',
    'tyo': 'チョ',
    'cya': 'チャ',
    'cyi': 'チィ',
    'cyu': 'チュ',
    'cye': 'チェ',
    'cyo': 'チョ',
    'tsa': 'ツァ',
    'tsi': 'ツィ',
    'tsu': 'ツ',
    'tse': 'ツェ',
    'tso': 'ツォ',
    'dzu': 'ヅ',
    'dya': 'ヂャ',
    'dyi': 'ヂィ',
    'dyu': 'ヂュ',
    'dye': 'ヂェ',
    'dyo': 'ヂョ',
    'thi': 'ティ',
    'thu': 'テュ',
    'dhi': 'ディ',
    'dhu': 'デュ',
    'nya': 'ニャ',
    'nyi': 'ニィ',
    'nyu': 'ニュ',
    'nye': 'ニェ',
    'nyo': 'ニョ',
    'hya': 'ヒャ',
    'hyi': 'ヒィ',
    'hyu': 'ヒュ',
    'hye': 'ヒェ',
    'hyo': 'ヒョ',
    'bya': 'ビャ',
    'byi': 'ビィ',
    'byu': 'ビュ',
    'bye': 'ビェ',
    'byo': 'ビョ',
    'pya': 'ピャ',
    'pyi': 'ピィ',
    'pyu': 'ピュ',
    'pye': 'ピェ',
    'pyo': 'ピョ',
    'fya': 'フャ',
    'fyu': 'フュ',
    'fyo': 'フョ',
    'mya': 'ミャ',
    'myi': 'ミィ',
    'myu': 'ミュ',
    'mye': 'ミェ',
    'myo': 'ミョ',
    'rya': 'リャ',
    'ryi': 'リィ',
    'ryu': 'リュ',
    'rye': 'リェ',
    'ryo': 'リョ',
    'wha': 'ウァ',
    'whi': 'ウィ',
    'whe': 'ウェ',
    'who': 'ウォ',
    'kwa': 'クァ',
    'gwa': 'グァ',

    // 2-letter syllables
    'ka': 'カ',
    'ki': 'キ',
    'ku': 'ク',
    'ke': 'ケ',
    'ko': 'コ',
    'ga': 'ガ',
    'gi': 'ギ',
    'gu': 'グ',
    'ge': 'ゲ',
    'go': 'ゴ',
    'sa': 'サ',
    'si': 'シ',
    'su': 'ス',
    'se': 'セ',
    'so': 'ソ',
    'za': 'ザ',
    'zi': 'ジ',
    'zu': 'ズ',
    'ze': 'ゼ',
    'zo': 'ゾ',
    'ja': 'ジャ',
    'ji': 'ジ',
    'ju': 'ジュ',
    'je': 'ジェ',
    'jo': 'ジョ',
    'ta': 'タ',
    'ti': 'チ',
    'tu': 'ツ',
    'te': 'テ',
    'to': 'ト',
    'da': 'ダ',
    'di': 'ヂ',
    'du': 'ヅ',
    'de': 'デ',
    'do': 'ド',
    'na': 'ナ',
    'ni': 'ニ',
    'nu': 'ヌ',
    'ne': 'ネ',
    'no': 'ノ',
    'ha': 'ハ',
    'hi': 'ヒ',
    'hu': 'フ',
    'he': 'ヘ',
    'ho': 'ホ',
    'fa': 'ファ',
    'fi': 'フィ',
    'fu': 'フ',
    'fe': 'フェ',
    'fo': 'フォ',
    'ba': 'バ',
    'bi': 'ビ',
    'bu': 'ブ',
    'be': 'ベ',
    'bo': 'ボ',
    'pa': 'パ',
    'pi': 'ピ',
    'pu': 'プ',
    'pe': 'ペ',
    'po': 'ポ',
    'ma': 'マ',
    'mi': 'ミ',
    'mu': 'ム',
    'me': 'メ',
    'mo': 'モ',
    'ya': 'ヤ',
    'yi': 'イ',
    'yu': 'ユ',
    'ye': 'イェ',
    'yo': 'ヨ',
    'ra': 'ラ',
    'ri': 'リ',
    'ru': 'ル',
    're': 'レ',
    'ro': 'ロ',
    'wa': 'ワ',
    'wi': 'ウィ',
    'wu': 'ウ',
    'we': 'ウェ',
    'wo': 'ヲ',
    'va': 'ヴァ',
    'vi': 'ヴィ',
    'vu': 'ヴ',
    've': 'ヴェ',
    'vo': 'ヴォ',
    'nn': 'ン',
    'ca': 'カ',
    'cu': 'ク',
    'co': 'コ',
    'qa': 'クァ',
    'qi': 'クィ',
    'qu': 'ク',
    'qe': 'クェ',
    'qo': 'クォ',

    // 1-letter vowels and punctuation
    'a': 'ア',
    'i': 'イ',
    'u': 'ウ',
    'e': 'エ',
    'o': 'オ',
    ',': '、',
    '.': '。',
  };
}

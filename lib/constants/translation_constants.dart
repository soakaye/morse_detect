/// Constants governing multilingual translation, API endpoints, and persistence.
abstract final class TranslationConstants {
  /// Persistence file name and web localStorage key.
  static const String settingsFileName = 'translation_settings.json';
  static const String webStorageKeySettings =
      'morse_detect_translation_settings_v1';
  static const String jsonKeyUserLanguage = 'user_language';
  static const String jsonKeyAutoSendTranslatedTx = 'auto_send_translated_tx';

  /// Language API codes and ML Kit BCP-47 codes.
  static const String codeOff = 'off';
  static const String codeEn = 'en';
  static const String codeJa = 'ja';
  static const String codeZhCn = 'zh-CN';
  static const String codeZhMlKit = 'zh';
  static const String codeKo = 'ko';
  static const String codeEs = 'es';
  static const String codeFr = 'fr';
  static const String codeDe = 'de';
  static const String codeIt = 'it';
  static const String codePt = 'pt';
  static const String codeRu = 'ru';
  static const String codeAr = 'ar';
  static const String codeHi = 'hi';
  static const String codeTh = 'th';
  static const String codeVi = 'vi';
  static const String codeId = 'id';

  /// Google Translate free endpoint configuration.
  static const String googleTranslateHost = 'translate.googleapis.com';
  static const String googleTranslatePath = '/translate_a/single';
  static const String queryKeyClient = 'client';
  static const String queryValueClientGtx = 'gtx';
  static const String queryKeySourceLang = 'sl';
  static const String queryKeyTargetLang = 'tl';
  static const String queryKeyDataType = 'dt';
  static const String queryValueDtTranslation = 't';
  static const String queryValueDtRomaji = 'rm';
  static const String queryKeyQuery = 'q';
  static const int googleResponseSegmentMinLen = 1;
  static const int googleResponseRomajiIndex = 2;
  static const int googleResponseSourceRomajiIndex = 3;

  /// MyMemory official free translation API configuration.
  static const String myMemoryHost = 'api.mymemory.translated.net';
  static const String myMemoryPath = '/get';
  static const String queryKeyLangPair = 'langpair';
  static const String langPairPipe = '|';
  static const String jsonKeyResponseData = 'responseData';
  static const String jsonKeyTranslatedText = 'translatedText';
  static const String jsonKeyResponseStatus = 'responseStatus';
  static const String jsonKeyResponseDetails = 'responseDetails';
  static const int myMemoryStatusOkInt = 200;
  static const String myMemoryStatusOkString = '200';

  /// HTTP and UI layout limits.
  static const int requestTimeoutSeconds = 12;
  static const int txPreviewMinLines = 1;
  static const int txPreviewMaxLines = 3;
  static const double inlineSpinnerSize = 14.0;
  static const double inlineSpinnerStrokeWidth = 2.0;
  static const double dialogMaxWidth = 460.0;
  static const double dialogMaxHeight = 520.0;
  static const double languageDropdownMaxWidth = 210.0;
  static const int asciiMinPrintable = 0x20;
  static const int asciiMaxPrintable = 0x7E;
  static const String listSeparatorCommaSpace = ', ';

  /// Common accented Latin character mapping for International Morse ASCII safety.
  static const Map<String, String> latinDiacriticMap = <String, String>{
    'á': 'a',
    'à': 'a',
    'â': 'a',
    'ä': 'a',
    'ã': 'a',
    'å': 'a',
    'ā': 'a',
    'ă': 'a',
    'ą': 'a',
    'Á': 'A',
    'À': 'A',
    'Â': 'A',
    'Ä': 'A',
    'Ã': 'A',
    'Å': 'A',
    'Ā': 'A',
    'Ă': 'A',
    'Ą': 'A',
    'é': 'e',
    'è': 'e',
    'ê': 'e',
    'ë': 'e',
    'ē': 'e',
    'ĕ': 'e',
    'ė': 'e',
    'ę': 'e',
    'ě': 'e',
    'É': 'E',
    'È': 'E',
    'Ê': 'E',
    'Ë': 'E',
    'Ē': 'E',
    'Ĕ': 'E',
    'Ė': 'E',
    'Ę': 'E',
    'Ě': 'E',
    'í': 'i',
    'ì': 'i',
    'î': 'i',
    'ï': 'i',
    'ī': 'i',
    'ĭ': 'i',
    'į': 'i',
    'İ': 'I',
    'Í': 'I',
    'Ì': 'I',
    'Î': 'I',
    'Ï': 'I',
    'Ī': 'I',
    'Ĭ': 'I',
    'Į': 'I',
    'ó': 'o',
    'ò': 'o',
    'ô': 'o',
    'ö': 'o',
    'õ': 'o',
    'ø': 'o',
    'ō': 'o',
    'ŏ': 'o',
    'ő': 'o',
    'Ó': 'O',
    'Ò': 'O',
    'Ô': 'O',
    'Ö': 'O',
    'Õ': 'O',
    'Ø': 'O',
    'Ō': 'O',
    'Ŏ': 'O',
    'Ő': 'O',
    'ú': 'u',
    'ù': 'u',
    'û': 'u',
    'ü': 'u',
    'ū': 'u',
    'ŭ': 'u',
    'ů': 'u',
    'ű': 'u',
    'ų': 'u',
    'Ú': 'U',
    'Ù': 'U',
    'Û': 'U',
    'Ü': 'U',
    'Ū': 'U',
    'Ŭ': 'U',
    'Ů': 'U',
    'Ű': 'U',
    'Ų': 'U',
    'ñ': 'n',
    'ń': 'n',
    'ň': 'n',
    'Ñ': 'N',
    'Ń': 'N',
    'Ň': 'N',
    'ç': 'c',
    'ć': 'c',
    'č': 'c',
    'Ç': 'C',
    'Ć': 'C',
    'Č': 'C',
    'ś': 's',
    'š': 's',
    'ş': 's',
    'Ś': 'S',
    'Š': 'S',
    'Ş': 'S',
    'ź': 'z',
    'ż': 'z',
    'ž': 'z',
    'Ź': 'Z',
    'Ż': 'Z',
    'Ž': 'Z',
    'ł': 'l',
    'Ł': 'L',
    'ý': 'y',
    'ÿ': 'y',
    'Ý': 'Y',
    'Ÿ': 'Y',
    'ß': 'ss',
    'æ': 'ae',
    'Æ': 'AE',
    'œ': 'oe',
    'Œ': 'OE',
  };
}

/// Default amateur radio CW Q-codes and English/Japanese abbreviation entries.
///
/// Japanese katakana/kanji domain strings are isolated exclusively inside this
/// module alongside `morse_tables.dart`, annotated with English meanings.
abstract final class AbbreviationDefaults {
  /// Default English / International CW abbreviations and Q-codes.
  ///
  /// Each entry uses the schema:
  /// `(id, code, expansion, aliases)`.
  static const List<(String, String, String, List<String>)> englishEntries =
      <(String, String, String, List<String>)>[
    ('en_cq', 'CQ', 'Calling any station', <String>['calling all stations', 'calling any station']),
    ('en_de', 'DE', 'from', <String>['from', 'this is']),
    ('en_k', 'K', 'over (go ahead)', <String>['over', 'go ahead']),
    ('en_kn', 'KN', 'over (named station only)', <String>['go ahead only']),
    ('en_ar', 'AR', 'end of message', <String>['end of message']),
    ('en_sk', 'SK', 'end of contact', <String>['end of contact', 'silent key']),
    ('en_bk', 'BK', 'break in', <String>['break in', 'back to you']),
    ('en_bt', 'BT', 'separator', <String>['new paragraph']),
    ('en_qth', 'QTH', 'location is', <String>['my location is', 'location is', 'location']),
    ('en_qsl', 'QSL', 'acknowledged', <String>['acknowledged', 'confirm receipt', 'i confirm']),
    ('en_qrm', 'QRM', 'interference from other stations', <String>['man-made interference', 'station interference']),
    ('en_qrn', 'QRN', 'static noise interference', <String>['static noise', 'atmospheric noise']),
    ('en_qrs', 'QRS', 'send more slowly', <String>['send slower', 'send more slowly', 'slow down']),
    ('en_qrq', 'QRQ', 'send faster', <String>['send faster', 'speed up']),
    ('en_qrt', 'QRT', 'stop transmitting', <String>['stop transmitting', 'closing down', 'signing off']),
    ('en_qrz', 'QRZ', 'who is calling me?', <String>['who is calling', 'who is calling me']),
    ('en_qsy', 'QSY', 'change frequency', <String>['change frequency', 'move frequency']),
    ('en_qso', 'QSO', 'two-way contact', <String>['contact', 'two-way contact', 'conversation']),
    ('en_qsb', 'QSB', 'signal fading', <String>['signal fading', 'fading']),
    ('en_rst', 'RST', 'signal report', <String>['signal report']),
    ('en_tnx', 'TNX', 'thank you', <String>['thank you very much', 'thank you', 'thanks']),
    ('en_tu', 'TU', 'thank you', <String>['thank you']),
    ('en_73', '73', 'best regards', <String>['best regards', 'kind regards', 'regards']),
    ('en_88', '88', 'love and kisses', <String>['love and kisses']),
    ('en_gm', 'GM', 'good morning', <String>['good morning']),
    ('en_ga', 'GA', 'good afternoon', <String>['good afternoon']),
    ('en_ge', 'GE', 'good evening', <String>['good evening']),
    ('en_gn', 'GN', 'good night', <String>['good night']),
    ('en_om', 'OM', 'old man (friend)', <String>['my friend', 'old man']),
    ('en_yl', 'YL', 'young lady', <String>['young lady']),
    ('en_xyl', 'XYL', 'wife', <String>['my wife', 'wife']),
    ('en_fb', 'FB', 'fine business (great)', <String>['fine business', 'very good', 'great']),
    ('en_wx', 'WX', 'weather', <String>['weather is', 'weather']),
    ('en_rig', 'RIG', 'radio transceiver', <String>['my radio', 'transceiver', 'radio']),
    ('en_ant', 'ANT', 'antenna', <String>['my antenna', 'antenna']),
    ('en_pwr', 'PWR', 'power', <String>['output power', 'transmit power', 'power']),
    ('en_pse', 'PSE', 'please', <String>['please']),
    ('en_ur', 'UR', 'your', <String>['your', 'you are']),
    ('en_hr', 'HR', 'here', <String>['here']),
    ('en_es', 'ES', 'and', <String>['and']),
    ('en_vy', 'VY', 'very', <String>['very']),
    ('en_r', 'R', 'roger (received)', <String>['roger', 'received', 'understood']),
    ('en_sri', 'SRI', 'sorry', <String>['sorry', 'i am sorry']),
    ('en_agn', 'AGN', 'again', <String>['again', 'repeat']),
    ('en_cul', 'CUL', 'see you later', <String>['see you later', 'catch you later']),
    ('en_hw', 'HW', 'how copy?', <String>['how copy', 'how do you copy']),
    ('en_dr', 'DR', 'dear', <String>['dear']),
    ('en_name', 'NAME', 'name is', <String>['my name is']),
    ('en_op', 'OP', 'operator', <String>['operator']),
  ];

  /// Default Japanese Wabun CW abbreviations and Japanese-meaning Q-codes.
  ///
  /// Each entry uses the schema:
  /// `(id, code, expansion, aliases)`.
  static const List<(String, String, String, List<String>)> japaneseEntries =
      <(String, String, String, List<String>)>[
    ('ja_hore', 'ホレ', '和文開始', <String>['わぶんかいし', '和文開始']), // HO-RE: Start of Wabun
    ('ja_rata', 'ラタ', '和文終了', <String>['わぶんしゅうりょう', '和文終了']), // RA-TA: End of Wabun
    ('ja_ari', 'アリ', 'ありがとう', <String>['ありがとう', 'ありがとうございます', '感謝']), // A-RI: Thank you
    ('ja_yoro', 'ヨロ', 'よろしく', <String>['よろしく', 'よろしくお願いします']), // YO-RO: Best regards
    ('ja_sayo', 'サヨ', 'さようなら', <String>['さようなら', 'さよなら']), // SA-YO: Goodbye
    ('ja_oha', 'オハ', 'おはようございます', <String>['おはよう', 'おはようございます']), // O-HA: Good morning
    ('ja_kon', 'コン', 'こんにちは', <String>['こんにちは', 'こんにちわ']), // KO-N: Good afternoon
    ('ja_konba', 'コンバ', 'こんばんは', <String>['こんばんは', 'こんばんわ']), // KO-N-BA: Good evening
    ('ja_riyo', 'リヨ', '了解', <String>['りょうかい', '了解', '了解しました']), // RI-YO: Roger / understood
    ('ja_douzo', 'ドウゾ', 'どうぞお送りください', <String>['どうぞ', 'どうぞお送りください', '送ってください']), // DO-U-ZO: Go ahead
    ('ja_mate', 'マテ', '少々お待ちください', <String>['まって', '待ってください', '少々お待ちください']), // MA-TE: Please wait
    ('ja_owari', 'オワリ', '送信終了', <String>['おわり', '終わり', '送信終了']), // O-WA-RI: End of transmission
    ('ja_tenki', 'テンキ', '天気は', <String>['てんき', '天気', '天気は']), // TE-N-KI: Weather
    ('ja_kan', 'カン', '感度は', <String>['かんど', '感度', '感度は']), // KA-N: Signal report / readability
    ('ja_namae', 'ナマエ', '名前は', <String>['なまえ', '名前', '名前は']), // NA-MA-E: Name
    ('ja_kikai', 'キカイ', '使用無線機は', <String>['むせんき', '無線機', 'リグ', '使用無線機は']), // KI-KA-I: Radio rig
    ('ja_ante', 'アンテ', 'アンテナは', <String>['あんてな', 'アンテナ', 'アンテナは']), // A-N-TE: Antenna
    ('ja_ware', 'ワレ', 'こちらは', <String>['こちらは', 'わたしは', '私は']), // WA-RE: This station / I am
    ('ja_sore', 'ソレ', 'そちらは', <String>['そちらは', 'あなたは']), // SO-RE: That station / you
    ('ja_koko', 'ココ', '当方所在地は', <String>['ここ', 'ここは', '当方所在地は', '所在地']), // KO-KO: Here / location
    ('ja_mata', 'マタ', 'またお会いしましょう', <String>['また', 'またあとで', 'またお会いしましょう']), // MA-TA: See you again
    ('ja_sugu', 'スグ', 'すぐに', <String>['すぐ', 'すぐに', 'まもなく']), // SU-GU: Immediately
    ('ja_ima', 'イマ', '現在', <String>['いま', '現在', 'ただいま']), // I-MA: Now
    ('ja_gome', 'ゴメ', 'ごめんなさい', <String>['ごめん', 'ごめんなさい', 'すみません']), // GO-ME: Sorry
    ('ja_hai', 'ハイ', 'はい（了解）', <String>['はい', 'はい了解']), // HA-I: Yes
    ('ja_iie', 'イイエ', 'いいえ', <String>['いいえ', 'ちがいます']), // I-I-E: No
    ('ja_qth', 'QTH', '所在地は', <String>['しょざいち', '所在地は', '場所は']), // QTH: Location
    ('ja_qsl', 'QSL', '受信確認しました', <String>['じゅしんかくにん', '受信確認しました', '確認しました']), // QSL: Confirmed
    ('ja_qrm', 'QRM', '混信あり', <String>['こんしん', '混信あり', '混信']), // QRM: Interference
    ('ja_qrn', 'QRN', '空電ノイズあり', <String>['のいず', 'ノイズ', '空電ノイズあり']), // QRN: Static noise
    ('ja_qrs', 'QRS', 'ゆっくり送ってください', <String>['ゆっくり送って', 'ゆっくり送ってください', '遅くして']), // QRS: Send slower
    ('ja_qrt', 'QRT', '送信を終了します', <String>['そうしんしゅうりょう', '送信を終了します', '終了します']), // QRT: Stop transmitting
    ('ja_qrz', 'QRZ', 'どなたが呼んでいますか', <String>['どなたですか', 'どなたが呼んでいますか']), // QRZ: Who is calling
    ('ja_73', '73', 'さようなら（ごきげんよう）', <String>['ごきげんよう', 'よろしくさようなら']), // 73: Best regards
  ];
}

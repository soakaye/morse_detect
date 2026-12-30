import 'ui_strings.dart';

/// Japanese localization lookup table keyed by [UiStrings] English values.
///
/// Japanese characters in this file provide localized UI copy and are
/// excluded from the English-only source check alongside `morse_tables.dart`
/// and `abbreviation_defaults.dart`.
abstract final class UiStringsJa {
  static const Map<String, String> map = <String, String>{
    UiStrings.appTitle: 'モールス信号ディテクタ',
    UiStrings.toggleThemeTooltip: 'テーマ切替',
    UiStrings.toggleLanguageTooltip: '表示言語切替 (EN / 日本語)',
    UiStrings.exportJsonTooltip: '解析レポートを JSON 出力',
    UiStrings.exportWavTooltip: '抽出モールス WAV を出力',
    UiStrings.copyTooltip: 'コピー',
    UiStrings.copiedNotification: 'クリップボードにコピーしました',

    // Navigation tabs.
    UiStrings.tabAnalyze: '解析',
    UiStrings.tabTransmit: '送信',
    UiStrings.tabConversation: '会話',
    UiStrings.tabAbbreviations: '略語',

    // Input source panel.
    UiStrings.inputSourceHeader: '音声入力',
    UiStrings.tabAudioFile: '音声ファイル',
    UiStrings.tabAudioUrl: 'URL',
    UiStrings.selectAudioFileButton: '音声ファイルを選択',
    UiStrings.clearFileTooltip: '選択ファイルを解除',
    UiStrings.clearFieldTooltip: '入力をクリア',
    UiStrings.demoSampleSelectorLabel: 'デモ音源 (Debug)',
    UiStrings.loadDemoSampleButton: 'デモ音源を読み込む',
    UiStrings.noFileSelectedHint:
        '対応音声ファイルを選択 (WAV, MP3, M4A, AAC, FLAC など)',
    UiStrings.urlFieldLabel: '音声 / メディア URL',
    UiStrings.urlFieldHint: 'https://example.com/morse_sample.wav',
    UiStrings.clipRangeOptionalLabel: '切り出し範囲（任意）',
    UiStrings.clipStartLabel: '開始 (s)',
    UiStrings.clipDurationLabel: '長さ (s)',
    UiStrings.optionalHint: '任意',
    UiStrings.analyzeButton: '音声を解析',
    UiStrings.reanalyzeButton: '再解析',
    UiStrings.analyzingStatus: '解析中...',
    UiStrings.loadingAudioStatus: '音声を読み込み中...',
    UiStrings.pendingChangesBadge: '未反映の変更あり',

    // Advanced parameters panel.
    UiStrings.advancedParametersHeader: '信号・タイミング設定',
    UiStrings.sectionDetectionWindow: '検出ウィンドウ',
    UiStrings.sectionFrequencyFilter: '周波数・フィルタ',
    UiStrings.sectionPulseTiming: 'パルス判定',
    UiStrings.autoWindowLabel: 'モールス区間を自動検出',
    UiStrings.autoTimingLabel: 'WPM 自動判定',
    UiStrings.contextMarginLabel: '前後マージン (s)',
    UiStrings.blockMinGapLabel: 'ブロック最小間隔 (s)',
    UiStrings.blockMinPulsesLabel: 'ブロック最小パルス数',
    UiStrings.windowStartLabel: '開始時刻 (s)',
    UiStrings.windowEndLabel: '終了時刻 (s)',
    UiStrings.carrierFreqOverrideLabel: 'キャリア周波数指定 (Hz)',
    UiStrings.highPassCutoffLabel: 'ハイパス (Hz)',
    UiStrings.lowPassCutoffLabel: 'ローパス (Hz)',
    UiStrings.bandpassWidthLabel: 'バンドパス幅 (±Hz)',
    UiStrings.harmonicRejectionLabel: 'ボーカル・音楽倍音を除去',
    UiStrings.offHint: 'オフ',
    UiStrings.autoDetectHint: '自動',
    UiStrings.thresholdRatioLabel: '包絡線しきい値比率',
    UiStrings.minPulseMsLabel: '最小パルス (ms)',
    UiStrings.dashThresholdMsLabel: '長点しきい値 (ms)',
    UiStrings.charGapMsLabel: '文字間ギャップ (ms)',
    UiStrings.wordGapMsLabel: '単語間ギャップ (ms)',
    UiStrings.resetDefaultsButton: '初期値に戻す',

    // Decoded results & empty states.
    UiStrings.decodedResultsHeader: '検出されたモールス符号',
    UiStrings.resultViewBoth: '両方',
    UiStrings.morsePatternLabel: 'モールス符号',
    UiStrings.internationalMorseLabel: '欧文モールス',
    UiStrings.wabunComposedLabel: '和文モールス（合成）',
    UiStrings.wabunRawLabel: '和文（生符号）',
    UiStrings.expandedEnglishLabel: '展開文（英語）',
    UiStrings.expandedJapaneseLabel: '展開文（日本語）',
    UiStrings.noMorseDetectedMessage:
        '現在のしきい値とウィンドウ設定ではモールス符号が検出されませんでした。',
    UiStrings.emptyStateTitle: '音声を選択して解析',
    UiStrings.emptyStateDescription:
        '左のパネルから音声ファイルや URL を選ぶと、波形・スペクトログラム・解読結果が表示されます。',
    UiStrings.detectedBlocksHeader: '検出ブロック',
    UiStrings.allBlocksSummaryTitle: '全ブロック統合テキスト',
    UiStrings.blockTimelineLabel: 'トラック全体タイムライン',
    UiStrings.timelineDragHint: 'タイムラインをドラッグして範囲を選択・再解析できます',
    UiStrings.reanalyzeRangeButton: '選択範囲を再解析',
    UiStrings.resetFullTrackButton: '全体に戻す',
    UiStrings.clearRangeTooltip: '選択範囲を解除',

    // Signal charts.
    UiStrings.signalChartsHeader: '波形・スペクトログラム解析',
    UiStrings.showSpectrogramToggle: 'スペクトログラム',
    UiStrings.showPulseLabelsToggle: 'パルスラベル',
    UiStrings.playSurroundingButton: '元音声を再生',
    UiStrings.playIsolatedButton: '抽出音を再生',
    UiStrings.stopAudioButton: '停止',
    UiStrings.shortPlaySurrounding: '元音声',
    UiStrings.shortPlayIsolated: '抽出音',
    UiStrings.legendDot: '短点',
    UiStrings.legendDash: '長点',
    UiStrings.legendDetectedRegion: '検出区間',
    UiStrings.seekHint: '再生中はグラフをタップしてシーク可能',
    UiStrings.chartDragRangeHint: '波形・グラフをドラッグして範囲を選択・再解析できます',

    // Pulse timing table.
    UiStrings.pulseTableHeader: 'パルス詳細',

    // Transmit tab.
    UiStrings.transmitHeader: 'モールス送信',
    UiStrings.languageEnglish: '英語 (欧文)',
    UiStrings.languageJapanese: '日本語 (和文)',
    UiStrings.autoAbbreviateLabel: '略語へ自動変換',
    UiStrings.transmitInputLabel: '送信メッセージ',
    UiStrings.transmitInputHintEnglish: '英語テキストを入力（例: Thank you, 73）',
    UiStrings.transmitInputHintJapanese: '漢字・ひらがな・カタカナを入力',
    UiStrings.convertToKanaButton: 'カナ変換',
    UiStrings.convertingToKanaStatus: '変換中...',
    UiStrings.convertedCwTextLabel: '符号化テキスト',
    UiStrings.dakutenNoteLabel:
        '和文モールスの仕様により、濁点・半濁点は基底文字＋符号に分解されます。',
    UiStrings.morsePreviewLabel: 'モールス符号プレビュー',
    UiStrings.transmitFreqLabel: '搬送波周波数',
    UiStrings.transmitWpmLabel: '送信速度',
    UiStrings.transmitDurationLabel: '再生時間',
    UiStrings.transmitButton: 'CW 送信',
    UiStrings.stopTransmitButton: '送信停止',
    UiStrings.exportTransmitWavButton: '送信 WAV 出力',
    UiStrings.lampActiveLabel: '送信中',
    UiStrings.lampIdleLabel: '待機中',
    UiStrings.wpmPresetSlow: '低速 (12)',
    UiStrings.wpmPresetStandard: '標準 (18)',
    UiStrings.wpmPresetFast: '高速 (25)',

    // Conversation tab.
    UiStrings.conversationHeader: 'モールス会話 (QSO)',
    UiStrings.silenceAutoCommitLabel: '無音で自動確定',
    UiStrings.clearConversationTooltip: '会話履歴を消去',
    UiStrings.conversationEmptyTitle: 'メッセージがありません',
    UiStrings.conversationEmptyDescription:
        'マイクや音声ファイルから受信するか、下の入力欄から送信してください。',
    UiStrings.micStartButton: 'マイク受信',
    UiStrings.micStopButton: '停止して解読',
    UiStrings.fileRxButton: 'ファイル受信',
    UiStrings.sampleRxButton: 'サンプル受信',
    UiStrings.sampleRxTooltip: 'テスト用の受信サンプルを読み込む',
    UiStrings.sendTransmitButton: '送信',
    UiStrings.conversationComposerHint: '送信メッセージを入力...',
    UiStrings.sourceBadgeMic: 'マイク受信',
    UiStrings.sourceBadgeFile: 'ファイル受信',
    UiStrings.sourceBadgeDemo: 'サンプル受信',
    UiStrings.sourceBadgeTx: '送信',
    UiStrings.replayAudioTooltip: '再生',
    UiStrings.inspectWaveformButton: '波形を見る',
    UiStrings.myLanguageLabel: '自分の言語',
    UiStrings.autoSendTranslationLabel: '翻訳後すぐ送信',
    UiStrings.offlineModelsButton: 'オフラインモデル',
    UiStrings.translateButton: '翻訳',
    UiStrings.translatingStatus: '翻訳中...',
    UiStrings.retryTranslateButton: '再試行',
    UiStrings.txPreviewLabel: '翻訳プレビュー（編集可）',
    UiStrings.clearPreviewTooltip: 'プレビューを閉じる',
    UiStrings.conversationOptionsTooltip: '会話オプション',
    UiStrings.conversationOptionsTitle: '会話オプション',
    UiStrings.onlinePrivacyNotice:
        '注意: オフラインモデル未使用時、翻訳テキストは外部の無料 REST API（Google Translate / MyMemory）へ送信されます。',
    UiStrings.confirmClearHistoryTitle: '会話履歴を消去しますか？',
    UiStrings.confirmClearHistoryBody:
        '現在のタイムライン上のメッセージがすべて削除されます。',
    UiStrings.clearConfirmButton: '消去',

    // Abbreviations tab.
    UiStrings.abbreviationsHeader: '略語定義',
    UiStrings.filterAll: 'すべて',
    UiStrings.searchAbbreviationsHint: 'コード・意味・別名を検索...',
    UiStrings.addAbbreviationButton: '追加',
    UiStrings.importJsonButton: 'JSON 取込',
    UiStrings.exportAbbrevJsonButton: 'JSON 出力',
    UiStrings.editTooltip: '編集',
    UiStrings.deleteTooltip: '削除',
    UiStrings.cancelButton: 'キャンセル',
    UiStrings.saveButton: '保存',
    UiStrings.closeButton: '閉じる',
    UiStrings.confirmDeleteAbbrevTitle: '略語を削除しますか？',
    UiStrings.confirmDeleteAbbrevBody: 'この略語定義を一覧から削除します。',
    UiStrings.emptySearchTitle: '一致する略語がありません',
    UiStrings.clearSearchButton: '検索をクリア',
    UiStrings.confirmResetTitle: '略語を初期化しますか？',
    UiStrings.confirmResetBody: 'カスタム略語を削除し、既定の定義へ戻します。',
    UiStrings.resetConfirmButton: '初期化する',
    UiStrings.undoButton: '元に戻す',
    UiStrings.deletedAbbrevPrefix: '削除しました: ',
    UiStrings.hobbyDisclaimerText:
        '遊び・趣味のソフトです（高精度ツールではありません）。更新予定はありません。',
    UiStrings.githubLinkLabel: 'GitHub',
    UiStrings.githubLinkTooltip: 'GitHub リポジトリを開く',
    UiStrings.addAbbreviationTitle: '略語を追加',
    UiStrings.editAbbreviationTitle: '略語を編集',
    UiStrings.abbrevCodeLabel: 'コード',
    UiStrings.abbrevExpansionLabel: '展開文',
    UiStrings.abbrevAliasesLabel: '別名（カンマ区切り）',

    // Offline models dialog.
    UiStrings.offlineModelsDialogTitle: 'オフライン翻訳モデル (ML Kit)',
    UiStrings.modelStatusDownloaded: 'ダウンロード済み',
    UiStrings.modelStatusNotDownloaded: '未ダウンロード',
    UiStrings.modelStatusDownloading: 'ダウンロード中...',
    UiStrings.downloadModelButton: '取得',
    UiStrings.deleteModelTooltip: 'モデルを削除',

    // Key error messages.
    UiStrings.errorEmptyFilePath: '音声ファイルを選択してください。',
    UiStrings.errorEmptyUrl: '音声またはメディアの URL を入力してください。',
    UiStrings.errorInvalidUrlScheme:
        'URL は https://（または http://localhost）で始めてください。',
    UiStrings.errorHttpsRequired:
        'HTTPS の URL のみ対応しています（HTTP は localhost のみ許可）。',
    UiStrings.errorUnsupportedFormat:
        'このプラットフォームで非対応の音声形式です。macOS/iOS/Windows は WAV, MP3, M4A, AAC, FLAC、Linux は WAV、Android/Web は OGG, WebM, Opus にも対応しています。',
    UiStrings.errorEmptyTransmitText: '送信するメッセージを入力してください。',
    UiStrings.errorNoEncodableSymbols:
        '入力テキストに符号化できるモールス文字がありません。',
  };
}

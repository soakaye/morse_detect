# モールス信号ディテクタ (`morse_detect`)

**言語**: [English](README.md) | 日本語

> [!IMPORTANT]
> **注意**: これはあくまで **遊び・趣味で作ったソフト** であり、高精度で真面目な解析ツールではありません。特にノイズや音楽が混ざる音源では誤検出・取りこぼしが普通にあります。実用・業務用・緊急用途には使用しないでください。また、**今後のアップデートや保守の予定はありません**（現状のまま公開しています）。

**Flutter (Dart)** で構築されたスタンドアロンのクロスプラットフォームアプリです。**欧文モールス（International Morse）** と **和文モールス（Wabun Morse）** の検出・略語展開・符号化・送信・会話（QSO）に対応し、UI は **英語 / 日本語** を切り替えられます。

対応プラットフォーム: **Android** / **iOS** / **macOS** / **Windows** / **Linux** / **Web**

---

## スクリーンショット

| 解析（検出ブロック・解読結果） | 解析（波形・スペクトログラム・包絡線） |
| :---: | :---: |
| ![解析タブ](docs/screenshots/ja/01_analyze.png) | ![波形・スペクトログラム](docs/screenshots/ja/02_analyze_charts.png) |

| 送信（自動略語変換・符号プレビュー） | 会話（QSO・ファイル受信） |
| :---: | :---: |
| ![送信タブ](docs/screenshots/ja/03_transmit.png) | ![会話タブ](docs/screenshots/ja/04_conversation.png) |

| 略語（英語・和文 CW 辞書） |
| :---: |
| ![略語タブ](docs/screenshots/ja/05_abbreviations.png) |

---

## 主な機能（4タブ構成）

### 1. 解析（Analyze）
- **音声入力（OS標準コーデックのみ・FFmpeg 非使用）**: ローカル音声ファイル、HTTPS 音声 URL（`localhost` / `127.0.0.1` / `::1` のみ HTTP 可、Web は CORS 必須）、YouTube メディア URL（ネイティブビルドのみ、Apple/Windows では MP4 優先）に対応。非対応拡張子は読み込み前に拒否します。
  - **macOS / iOS / Windows**: `WAV`, `MP3`, `M4A`, `AAC`, `FLAC`
  - **Linux**: `WAV`（純粋 Dart デコーダ: 8/16/24/32-bit PCM & 32-bit IEEE float）
  - **Android / Web**: `WAV`, `MP3`, `M4A`, `AAC`, `OGG`, `FLAC`, `WebM`, `Opus`
- **一時ファイルの安全なライフサイクル**: 圧縮音声デコード時の一時ファイルは `finally` で即座に削除し、解析後の再生クリップ（元音声 / 抽出音）はネイティブ・Web ともにメモリ上（`BytesSource`）で保持します。加えてアプリ終了時（`AppLifecycleListener.onExitRequested` / `onDetach` / `dispose`）と起動時（クラッシュ対策）に一時ディレクトリをクリーンアップします。
- **DSP 解析エンジン（バックグラウンド Isolate）**: `package:fftea` による FFT キャリア検出、2D STFT マルチブロック抽出、4次ゼロ位相バターワースバンドパスフィルタ（`filtfilt`）、Hilbert 包絡線、STFT Magma スペクトログラム、適応 WPM / 手動しきい値パルス判定。
- **ブロック操作と波形範囲再解析**: タイムラインタップによるブロック中央スクロール、各ブロックカード上の「元音声 / 抽出音」インライン再生・停止ボタン、およびタイムラインや波形グラフ上でのドラッグ範囲選択＋選択範囲再解析（全体に戻す対応）。
- **結果表示・エクスポート**: Q 符号や英日略語の自動展開文、表示フィルタ（`両方 / EN / JA`）、再生中タップシーク、抽出 WAV 保存、解析レポート JSON 出力。

### 2. 送信（Transmit）
- **双方向テキスト→CW 符号化**: 英語、ひらがな、カタカナ、漢字混じり文に対応（カナ変換ボタン＋送信時自動変換、小書き仮名正規化、濁点・半濁点分解注記）。
- **自動略語変換 & エンコードキャッシュ**: 最長一致で標準 CW 略語へ自動圧縮。生成音声・符号化結果をキャッシュして UI 再描画時の冗長処理を防ぎます。
- **トーン再生・ランプ・モールス信号プログレスバー**: 周波数（`300-2000 Hz`）・速度（`5-40 WPM`、`低速 (12) / 標準 (18) / 高速 (25)` プリセット）、固定スケール横スクロールのモールス信号インジケータ、16-bit mono WAV エクスポート。

### 3. 会話（Conversation / QSO）
- **欧文 / 和文モード切替 & UI 言語切替**: モールス言語と UI 表示言語（AppBar の言語アイコン）を独立して切り替え可能。
- **ハイブリッド受信（マイク / ファイル）**: リアルタイム RMS レベルメーター付きマイク録音（無音自動確定 `1.8 s` 対応）と音声ファイル受信。
- **タイムライン & 波形連携**: 自動スクロール、再生ボタン、モールス信号インジケータ、解析タブへそのまま遷移できる「波形を見る」ボタン、履歴消去確認ダイアログ。
- **多言語翻訳（モバイルはオフライン優先）**: Android/iOS ではユーザーが明示ダウンロードした Google ML Kit モデル（各 ~30 MB）でオフライン翻訳し、デスクトップ・Web・未取得言語では無料の REST API（Google Translate / MyMemory）へフォールバック。翻訳プレビュー必須時は主ボタンが「翻訳」に切り替わります。

### 4. 略語（Abbreviations）
- **組み込み CW 辞書**: 英語 Q 符号・略語（約 49 件）と和文略語・Q 符号（約 34 件）を初期収録。
- **CRUD & 永続化**: 検索（空検索状態あり）、言語フィルタ（`すべて / 英語 / 日本語`）、追加・編集・削除（確認ダイアログ + SnackBar「元に戻す」）、初期化、ローカル JSON 永続化（Web は `localStorage`）、JSON インポート／エクスポート。

---

## セキュリティとプラットフォーム権限

- **Android**: `INTERNET`, `RECORD_AUDIO`（`allowBackup="false"`, `usesCleartextTraffic="false"`）
- **iOS**: `NSMicrophoneUsageDescription`、安全な `CFGetTypeID` チェックとストリーミング WAV 出力
- **macOS**: App Sandbox **有効**（`com.apple.security.app-sandbox = true`）、ネットワーククライアント、ユーザー選択ファイル読み書き、マイク入力権限
- **Windows**: Media Foundation ベースのストリーミング WAV デコーダ（`windows/runner/audio_decoder_channel.cpp`）
- **Web**: `web/index.html` に `Content-Security-Policy` を設定。ブラウザ Web Audio API（`decodeAudioData`）で処理し、音声データはサーバーにも永続ストレージにも保存されません。

---

## ビルド・テスト・リリース

```bash
flutter pub get
dart analyze --fatal-infos
flutter test --reporter expanded
```

各プラットフォーム向けビルド例:

```bash
flutter build apk --release        # Android APK
flutter build ios --release        # iOS
flutter build macos --debug        # macOS デバッグ版（デモ音源・サンプル受信有効）
flutter build macos --release      # macOS リリース版
flutter build windows --release    # Windows リリース版
flutter build linux --release      # Linux リリース版
flutter build web --release        # Web (JavaScript)
flutter build web --wasm           # Web (WebAssembly)
```

Windows (x64) 版の GitHub Release インストーラ（Inno Setup `.exe`）は `v*` タグの push（例: `v1.0.0`）をトリガーに [.github/workflows/release-windows.yml](.github/workflows/release-windows.yml) で自動ビルド・公開されます。

---

## コーディング規約

開発者および AI コーディングエージェント向けの必須規約（英語のみルール、マジックリテラル禁止、モジュール分割基準、非 FFmpeg / セキュリティ / 一時ファイル方針、検証コマンド）は [AGENTS.md](AGENTS.md)（および `.agents/rules/modularity.md`）に集約されています。静的ルールは `test/coding_standards_test.dart` で自動検証されます。

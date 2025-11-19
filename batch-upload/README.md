# ICP Batch Upload Tool

Internet Computer のストレージに動画ファイルをアップロードするバッチ処理ツール。ffmpeg を使用した動画圧縮機能も提供します。

## 機能

- 動画ファイルの圧縮（ffmpeg）
- チャンク化してアップロード
- ICP Canister への自動アップロード
- 進捗表示

## セットアップ

### 前提条件

- Node.js 18+ がインストールされていること
- ffmpeg がインストールされていること

#### ffmpeg のインストール

**Windows:**
```bash
# Chocolatey を使用
choco install ffmpeg

# または Scoop を使用
scoop install ffmpeg
```

**macOS:**
```bash
brew install ffmpeg
```

**Linux:**
```bash
sudo apt-get install ffmpeg
```

### インストール

```bash
cd batch-upload
npm install
```

### 環境変数の設定

`.env` ファイルを作成して、Canister ID を設定します：

```bash
cp .env.example .env
```

`.env` を編集：
```
MANAGED_CANISTER_ID=your-managed-canister-id
STORAGE_CANISTER_ID=your-storage-canister-id
STREAMING_CANISTER_ID=your-streaming-canister-id
DFX_NETWORK=local
IC_HOST=http://localhost:4943
```

## 使い方

### ビルド

```bash
npm run build
```

### 動画をアップロード

```bash
# 圧縮せずにアップロード
npm run dev -- upload -f /path/to/video.mp4 -g "マイビデオ"

# 圧縮してからアップロード
npm run dev -- upload -f /path/to/video.mp4 -g "マイビデオ" --compress

# 圧縮ファイルの出力先を指定
npm run dev -- upload -f /path/to/video.mp4 -g "マイビデオ" --compress -o /path/to/compressed.mp4
```

### 動画を圧縮のみ

```bash
npm run dev -- compress -f /path/to/input.mp4 -o /path/to/output.mp4
```

## オプション

### upload コマンド

- `-f, --file <path>`: アップロードする動画ファイルのパス（必須）
- `-g, --group <name>`: グループ名（必須）
- `-c, --compress`: アップロード前に圧縮する（オプション）
- `-o, --output <path>`: 圧縮後のファイルの出力先（オプション）

### compress コマンド

- `-f, --file <path>`: 入力ファイルのパス（必須）
- `-o, --output <path>`: 出力ファイルのパス（必須）

## 環境変数

| 変数名 | 説明 | デフォルト値 |
|--------|------|-------------|
| `MANAGED_CANISTER_ID` | Managed Canister の ID | - |
| `STORAGE_CANISTER_ID` | Storage Canister の ID | - |
| `STREAMING_CANISTER_ID` | Streaming Canister の ID | - |
| `DFX_NETWORK` | DFX ネットワーク | `local` |
| `IC_HOST` | IC ホスト URL | `http://localhost:4943` |
| `CHUNK_SIZE` | チャンクサイズ（バイト） | `2097152` (2MB) |
| `FFMPEG_PRESET` | ffmpeg プリセット | `medium` |
| `FFMPEG_CRF` | ffmpeg CRF 値 | `23` |

## トラブルシューティング

### ffmpeg が見つからない

```
Error: Cannot find ffmpeg
```

ffmpeg がインストールされていることを確認してください。また、PATH に ffmpeg が含まれているか確認してください。

### Canister に接続できない

```
Error: Failed to connect to canister
```

- `.env` ファイルの Canister ID が正しいか確認
- DFX ローカルネットワークが起動しているか確認（`dfx start`）

## ライセンス

MIT

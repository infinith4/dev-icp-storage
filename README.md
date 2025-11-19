# ICP Storage Project V1

Internet Computer を利用した動画ファイル管理・Streaming 再生アプリケーション

## 概要

このプロジェクトは、Internet Computer (ICP) のCanister を活用して、動画ファイルをアップロード・保存し、ストリーミング再生する機能を提供します。

### 主な機能

- **動画ファイルのアップロード**: チャンク化した動画ファイルを ICP Canister に保存
- **ストリーミング再生**: Web ブラウザで動画をストリーミング再生
- **動画圧縮**: ffmpeg を使用した動画圧縮（バッチ処理）
- **グループ管理**: 動画をグループ単位で整理

## システム構成

### Backend (ICP Canisters)

1. **Managed Canister** (`icp-storage/src/managed.mo`)
   - ファイルメタデータの管理
   - Storage Canister への割り当て管理
   - グループ管理

2. **Storage Canister** (`icp-storage/src/storage.mo`)
   - チャンク化された動画データの保存
   - チャンクの取得

3. **Streaming Canister** (`icp-storage/src/streaming.mo`)
   - HTTP ストリーミングエンドポイント
   - ストリーミング再生の管理

### Frontend

- **Next.js アプリケーション** (`icp-storage/frontend/`)
  - 動画アップロード UI
  - ファイル一覧表示
  - 動画プレイヤー

### Batch Upload Tool

- **Node.js CLI ツール** (`batch-upload/`)
  - ffmpeg による動画圧縮
  - チャンク化アップロード

## セットアップ

### 前提条件

- [DFX](https://internetcomputer.org/docs/current/developer-docs/setup/install/) 0.15.0+
- Node.js 18+
- npm または yarn
- ffmpeg（バッチアップロードツール使用時）

### 1. リポジトリのクローン

```bash
git clone <repository-url>
cd dev-icp-storage
```

### 2. DFX のインストール（未インストールの場合）

```bash
sh -ci "$(curl -fsSL https://internetcomputer.org/install.sh)"
```

### 3. ローカル Internet Computer の起動

```bash
cd icp-storage
dfx start --background
```

### 4. Canister のデプロイ

```bash
# Canister をデプロイ
dfx deploy
```

デプロイ後、Canister ID が表示されます。これらをメモしてください。

```
Deployed canisters.
URLs:
  Backend canister via Candid interface:
    managed: http://127.0.0.1:4943/?canisterId=<candid-ui-id>&id=<managed-id>
    storage: http://127.0.0.1:4943/?canisterId=<candid-ui-id>&id=<storage-id>
    streaming: http://127.0.0.1:4943/?canisterId=<candid-ui-id>&id=<streaming-id>
```

### 5. Frontend のセットアップ

```bash
cd frontend
npm install

# .env.local ファイルを作成
cp .env.local.example .env.local
```

`.env.local` を編集して、Canister ID を設定：

```
NEXT_PUBLIC_MANAGED_CANISTER_ID=<managed-canister-id>
NEXT_PUBLIC_STORAGE_CANISTER_ID=<storage-canister-id>
NEXT_PUBLIC_STREAMING_CANISTER_ID=<streaming-canister-id>
```

### 6. Frontend の起動

```bash
npm run dev
```

ブラウザで `http://localhost:3000` を開きます。

### 7. バッチアップロードツールのセットアップ（オプション）

```bash
cd ../batch-upload
npm install

# .env ファイルを作成
cp .env.example .env
```

`.env` を編集して、Canister ID を設定してください。

## 使い方

### Web UI での動画アップロード

1. ブラウザで `http://localhost:3000` を開く
2. グループ名を入力
3. 動画ファイルを選択
4. 「アップロード」ボタンをクリック
5. アップロードが完了したら、ファイル一覧に表示されます
6. ファイルをクリックして動画を再生

### CLI での動画アップロード

```bash
cd batch-upload

# 圧縮してアップロード
npm run dev -- upload -f /path/to/video.mp4 -g "マイビデオ" --compress

# 圧縮せずにアップロード
npm run dev -- upload -f /path/to/video.mp4 -g "マイビデオ"
```

## 開発

### Canister のビルド

```bash
cd icp-storage
dfx build
```

### Canister のテスト

```bash
# Managed Canister のテスト
dfx canister call managed createGroup "(\"テストグループ\")"
dfx canister call managed listGroups "()"
```

### Frontend の開発

```bash
cd icp-storage/frontend
npm run dev
```

## プロジェクト構造

```
dev-icp-storage/
├── icp-storage/
│   ├── src/
│   │   ├── managed.mo       # Managed Canister
│   │   ├── storage.mo       # Storage Canister
│   │   └── streaming.mo     # Streaming Canister
│   ├── frontend/
│   │   ├── app/             # Next.js App Router
│   │   ├── components/      # React コンポーネント
│   │   └── utils/           # API ユーティリティ
│   └── dfx.json             # DFX 設定
├── batch-upload/
│   ├── src/
│   │   ├── index.ts         # CLI エントリーポイント
│   │   ├── compress.ts      # 動画圧縮
│   │   └── upload.ts        # アップロード処理
│   └── package.json
├── docs/
│   ├── DEPLOYMENT.md        # デプロイガイド
│   ├── QUICKSTART.md        # クイックスタート
│   └── ICP_STORAGE_PROJECT_V1.md  # プロジェクト仕様
├── CLAUDE.md                # Claude Code 用ガイド
└── README.md
```

## トラブルシューティング

### DFX が起動しない

```bash
# DFX を停止して再起動
dfx stop
dfx start --clean --background
```

### Canister にアクセスできない

- `.env.local` の Canister ID が正しいか確認
- DFX が起動しているか確認（`dfx ping`）

### アップロードが失敗する

- ファイルサイズが大きすぎる場合、圧縮オプションを使用
- Chunk サイズを調整（`.env` の `CHUNK_SIZE`）

## 今後の拡張予定

- [ ] 複数 Storage Canister の動的生成
- [ ] Canister 間での負荷分散
- [ ] 動画のサムネイル生成
- [ ] アクセス制御・認証機能
- [ ] 動画のトランスコーディング

## ドキュメント

- [クイックスタートガイド](docs/QUICKSTART.md) - 5分で起動する手順
- [デプロイガイド](docs/DEPLOYMENT.md) - ローカル環境・本番環境へのデプロイ手順
- [プロジェクト仕様](docs/ICP_STORAGE_PROJECT_V1.md) - タスク一覧と仕様

## ライセンス

MIT

## 参考資料

- [Internet Computer Documentation](https://internetcomputer.org/docs)
- [DFX Commands](https://internetcomputer.org/docs/current/references/cli-reference/)
- [Motoko Programming Language](https://internetcomputer.org/docs/current/motoko/main/motoko)

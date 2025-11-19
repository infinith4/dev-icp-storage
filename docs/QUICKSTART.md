# クイックスタートガイド

5分で ICP Storage Project V1 を起動する手順です。

## 1. DFX のインストール（初回のみ）

```bash
sh -ci "$(curl -fsSL https://internetcomputer.org/install.sh)"
```

Windows の場合は WSL を使用してください。

## 2. プロジェクトのセットアップ

```bash
# プロジェクトディレクトリに移動
cd icp-storage

# DFX を起動
dfx start --background

# Canister をデプロイ
dfx deploy
```

## 3. Canister ID の取得と環境変数設定

```bash
# Canister ID を確認
echo "Managed: $(dfx canister id managed)"
echo "Storage: $(dfx canister id storage)"
echo "Streaming: $(dfx canister id streaming)"

# Frontend の環境変数を設定
cd frontend
cat > .env.local << EOF
NEXT_PUBLIC_MANAGED_CANISTER_ID=$(dfx canister id managed)
NEXT_PUBLIC_STORAGE_CANISTER_ID=$(dfx canister id storage)
NEXT_PUBLIC_STREAMING_CANISTER_ID=$(dfx canister id streaming)
NODE_ENV=development
EOF

# 依存関係をインストール
npm install

# Frontend を起動
npm run dev
```

## 4. 初期設定

別のターミナルで：

```bash
cd icp-storage

# グループを作成
dfx canister call managed createGroup "(\"Default Group\")"

# Storage Canister を登録
STORAGE_ID=$(dfx canister id storage)
dfx canister call managed registerStorageCanister "(0, principal \"$STORAGE_ID\")"
```

## 5. ブラウザでアクセス

http://localhost:3000 を開いて、動画をアップロード・再生できます。

## バッチアップロードツールの使用（オプション）

```bash
cd batch-upload

# 依存関係をインストール
npm install

# 環境変数を設定
cat > .env << EOF
MANAGED_CANISTER_ID=$(cd ../icp-storage && dfx canister id managed)
STORAGE_CANISTER_ID=$(cd ../icp-storage && dfx canister id storage)
STREAMING_CANISTER_ID=$(cd ../icp-storage && dfx canister id streaming)
IC_HOST=http://localhost:4943
CHUNK_SIZE=2097152
FFMPEG_PRESET=medium
FFMPEG_CRF=23
EOF

# ビルド
npm run build

# 動画をアップロード（圧縮あり）
npm run dev -- upload -f /path/to/video.mp4 -g "Default Group" --compress
```

## トラブルシューティング

### DFX が起動しない

```bash
dfx stop
dfx start --clean --background
```

### Frontend が起動しない

```bash
cd icp-storage/frontend
rm -rf node_modules .next
npm install
npm run dev
```

### アップロードエラー

1. DFX が起動しているか確認: `dfx ping`
2. Canister ID が正しいか確認
3. グループと Storage Canister が登録されているか確認

```bash
dfx canister call managed listGroups "()"
```

## 停止方法

```bash
# Frontend を停止（Ctrl+C）

# DFX を停止
dfx stop
```

## 次のステップ

- [README.md](../README.md) - 詳細なドキュメント
- [DEPLOYMENT.md](./DEPLOYMENT.md) - デプロイガイド
- [ICP_STORAGE_PROJECT_V1.md](./ICP_STORAGE_PROJECT_V1.md) - プロジェクト仕様

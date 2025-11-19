# デプロイガイド

ICP Storage Project V1 のデプロイ手順を説明します。

## ローカル環境へのデプロイ

### 1. DFX の起動

```bash
cd icp-storage
dfx start --background
```

### 2. Canister のデプロイ

```bash
dfx deploy
```

すべての Canister が正常にデプロイされると、以下のような出力が表示されます：

```
Deployed canisters.
URLs:
  Backend canister via Candid interface:
    managed: http://127.0.0.1:4943/?canisterId=...&id=...
    storage: http://127.0.0.1:4943/?canisterId=...&id=...
    streaming: http://127.0.0.1:4943/?canisterId=...&id=...
```

### 3. Canister ID の確認

```bash
dfx canister id managed
dfx canister id storage
dfx canister id streaming
```

### 4. 環境変数の設定

Frontend と Batch Upload ツールの `.env` ファイルに、Canister ID を設定します。

**Frontend (`icp-storage/frontend/.env.local`):**

```bash
NEXT_PUBLIC_MANAGED_CANISTER_ID=$(dfx canister id managed)
NEXT_PUBLIC_STORAGE_CANISTER_ID=$(dfx canister id storage)
NEXT_PUBLIC_STREAMING_CANISTER_ID=$(dfx canister id streaming)
```

**Batch Upload (`batch-upload/.env`):**

```bash
MANAGED_CANISTER_ID=$(dfx canister id managed)
STORAGE_CANISTER_ID=$(dfx canister id storage)
STREAMING_CANISTER_ID=$(dfx canister id streaming)
IC_HOST=http://localhost:4943
```

### 5. 初期設定

グループを作成し、Storage Canister を登録します：

```bash
# グループを作成
dfx canister call managed createGroup "(\"Default Group\")"

# 出力: (0 : nat)  <- グループ ID

# Storage Canister を登録
STORAGE_ID=$(dfx canister id storage)
dfx canister call managed registerStorageCanister "(0, principal \"$STORAGE_ID\")"

# 出力: (true)
```

### 6. 動作確認

```bash
# グループ一覧を取得
dfx canister call managed listGroups "()"

# ファイル一覧を取得
dfx canister call managed listAllFiles "()"
```

## Internet Computer メインネットへのデプロイ

### 前提条件

- Cycles wallet が設定されていること
- 十分な Cycles があること

### 1. ネットワークの確認

```bash
dfx identity get-principal
dfx identity get-wallet
```

### 2. Canister の作成

```bash
dfx canister --network ic create managed
dfx canister --network ic create storage
dfx canister --network ic create streaming
```

### 3. ビルド

```bash
dfx build --network ic
```

### 4. デプロイ

```bash
dfx deploy --network ic
```

### 5. Canister ID の確認

```bash
dfx canister --network ic id managed
dfx canister --network ic id storage
dfx canister --network ic id streaming
```

### 6. 環境変数の更新

メインネット用の環境変数を設定します：

**Frontend:**

```
NEXT_PUBLIC_MANAGED_CANISTER_ID=<mainnet-managed-id>
NEXT_PUBLIC_STORAGE_CANISTER_ID=<mainnet-storage-id>
NEXT_PUBLIC_STREAMING_CANISTER_ID=<mainnet-streaming-id>
NODE_ENV=production
```

**Batch Upload:**

```
MANAGED_CANISTER_ID=<mainnet-managed-id>
STORAGE_CANISTER_ID=<mainnet-storage-id>
STREAMING_CANISTER_ID=<mainnet-streaming-id>
IC_HOST=https://ic0.app
```

### 7. Frontend のビルドとデプロイ

```bash
cd frontend
npm run build

# Vercel、Netlify などにデプロイ
# または静的ファイルを任意のホスティングサービスにアップロード
```

## アップグレード

Canister のコードを更新した場合：

```bash
# ローカル
dfx deploy

# メインネット
dfx deploy --network ic
```

## モニタリング

### Canister のステータス確認

```bash
dfx canister status managed
dfx canister status storage
dfx canister status streaming
```

### Cycles の確認

```bash
dfx canister --network ic status managed
```

## バックアップ

Canister のステート（persistent 変数）は自動的に保持されますが、定期的なバックアップを推奨します。

```bash
# Canister の情報をエクスポート
dfx canister call managed listAllFiles "()" > backup/files_$(date +%Y%m%d).txt
dfx canister call managed listGroups "()" > backup/groups_$(date +%Y%m%d).txt
```

## トラブルシューティング

### デプロイが失敗する

```bash
# クリーンビルド
dfx build --check
dfx deploy --mode reinstall
```

### Cycles が不足している

```bash
# Cycles を追加
dfx canister --network ic deposit-cycles <amount> managed
```

### Canister が応答しない

```bash
# Canister を再起動
dfx canister stop managed
dfx canister start managed
```

## セキュリティ

### 本番環境での推奨事項

1. **アクセス制御の実装**: 認証・認可機能を追加
2. **Rate Limiting**: DoS 攻撃対策
3. **入力検証**: アップロードするファイルの検証
4. **HTTPS の使用**: 本番環境では必ず HTTPS を使用

## パフォーマンス最適化

### Chunk サイズの調整

大きなファイルをアップロードする場合、Chunk サイズを調整：

```
CHUNK_SIZE=4194304  # 4MB
```

### Canister のスケーリング

複数の Storage Canister を追加して負荷を分散：

```bash
# 新しい Storage Canister を作成
dfx canister create storage2
dfx deploy storage2

# グループに登録
STORAGE2_ID=$(dfx canister id storage2)
dfx canister call managed registerStorageCanister "(0, principal \"$STORAGE2_ID\")"
```

## 参考資料

- [DFX Deploy Command](https://internetcomputer.org/docs/current/references/cli-reference/dfx-deploy)
- [Canister Lifecycle](https://internetcomputer.org/docs/current/developer-docs/backend/motoko/canister-lifecycle)
- [Cycles Management](https://internetcomputer.org/docs/current/developer-docs/gas-cost)

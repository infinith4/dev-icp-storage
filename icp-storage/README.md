# ICP File Storage

Internet Computer上でファイルをアップロード・管理するためのMotokoキャニスターとバッチスクリプト。

## セットアップ

1. DFX SDKのインストール (まだの場合):
```bash
sh -ci "$(curl -fsSL https://internetcomputer.org/install.sh)"
```

2. ローカルレプリカの起動:
```bash
cd icp-storage
dfx start --background
```

3. キャニスターのデプロイ:
```bash
dfx deploy
```

## 使用方法

### ファイルのアップロード

基本的な使用方法:
```bash
./upload.sh /path/to/file.pdf
```

オプション付き:
```bash
./upload.sh ./image.png -n "my-image.png" -t "image/png"
```

### コマンドラインから直接操作

ファイル一覧の取得:
```bash
dfx canister call file_storage listFiles
```

ファイルメタデータの取得:
```bash
dfx canister call file_storage getFileMetadata "(0)"
```

ファイルのダウンロード:
```bash
dfx canister call file_storage downloadFile "(0)"
```

ファイルの削除:
```bash
dfx canister call file_storage deleteFile "(0)"
```

ファイル数の取得:
```bash
dfx canister call file_storage getFileCount
```

## 機能

- ファイルのアップロード (Blob形式)
- ファイルのダウンロード
- ファイルメタデータの管理 (名前、サイズ、Content-Type、アップロード日時)
- ファイル一覧の取得
- ファイルの削除
- キャニスターアップグレード時のデータ永続化

## 注意事項

- ファイルサイズには制限があります (ICPのメッセージサイズ制限: 約2MB)
- 大きなファイルをアップロードする場合は、チャンク分割が必要です

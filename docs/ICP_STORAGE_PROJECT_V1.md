# ICP Storage Project V1 のタスク一覧

**コンセプト:**

Internet Computer 内の Canister を作成して動画ファイルをアップロードし、Streaming 再生する。

## 実装

### Streaming 再生機能

- [ ] Streaming Canister はStreaming 再生専用とする。
- [ ] Streaming Canister と 動画保管用のCaninster 群は1対多の関係性

### Managed 機能

- [ ] Canister は動画ファイルごとにGroup化（動画ごとにどのGroup に配置するかを決める。Group 内で複数のCaninster がManaged Canisterによって自動生成される）
- [ ] Managed Canister はアップロードされたファイルの管理用とする。
- [ ] Managed Canister がどのCaninster に配置するか管理する。
- [ ] Managed Canister と 動画保管用のCaninster 群は1対多の関係性
- [ ] Caninster  上にファイルをアップロードするのに時間がかかり過ぎるため、ffmpeeg で圧縮したうえでChunk にしてアップロードすること。
- [ ] Canister 内でChunk 化されたファイルを管理する。

### システム構成

- [ ] アップロード用バッチ処理アプリ
- [ ] Frontend （Streaming 再生、ファイルアップロード（Managed 用））
- [ ] Streaming Backend API （Streaming 再生用）
- [ ] Managed Backend API (アップロード用API)

import Blob "mo:base/Blob";
import Array "mo:base/Array";
import Nat "mo:base/Nat";
import Text "mo:base/Text";
import Principal "mo:base/Principal";
import HashMap "mo:base/HashMap";
import Hash "mo:base/Hash";
import Iter "mo:base/Iter";
import Buffer "mo:base/Buffer";

// Streaming Canister: 動画のストリーミング再生を管理
persistent actor StreamingCanister {

  type FileId = Nat;
  type ChunkIndex = Nat;
  type CanisterId = Principal;

  // ファイルのストリーミング情報
  type StreamingInfo = {
    fileId: FileId;
    storageCanisterId: CanisterId;
    totalChunks: Nat;
    chunkSize: Nat;
    contentType: Text;
  };

  // ストリーミングセッション
  type StreamingSession = {
    fileId: FileId;
    currentChunkIndex: ChunkIndex;
    storageCanisterId: CanisterId;
  };

  // HTTP ストリーミングレスポンス
  type StreamingCallbackToken = {
    fileId: FileId;
    chunkIndex: ChunkIndex;
    storageCanisterId: CanisterId;
  };

  type StreamingStrategy = {
    #Callback: {
      callback: shared query (StreamingCallbackToken) -> async ?{
        body: Blob;
        token: ?StreamingCallbackToken;
      };
      token: StreamingCallbackToken;
    };
  };

  type HttpRequest = {
    method: Text;
    url: Text;
    headers: [(Text, Text)];
    body: Blob;
  };

  type HttpResponse = {
    status_code: Nat16;
    headers: [(Text, Text)];
    body: Blob;
    streaming_strategy: ?StreamingStrategy;
  };

  // ステート変数
  private stable var stableStreamingInfo: [(FileId, StreamingInfo)] = [];
  private transient var streamingInfoMap = HashMap.HashMap<FileId, StreamingInfo>(10, Nat.equal, Hash.hash);

  // アップグレード時の状態保持
  system func preupgrade() {
    stableStreamingInfo := Iter.toArray(streamingInfoMap.entries());
  };

  system func postupgrade() {
    streamingInfoMap := HashMap.fromIter<FileId, StreamingInfo>(stableStreamingInfo.vals(), 10, Nat.equal, Hash.hash);
    stableStreamingInfo := [];
  };

  // ストリーミング情報を登録
  public func registerFile(
    fileId: FileId,
    storageCanisterId: CanisterId,
    totalChunks: Nat,
    chunkSize: Nat,
    contentType: Text
  ) : async Bool {
    let info: StreamingInfo = {
      fileId = fileId;
      storageCanisterId = storageCanisterId;
      totalChunks = totalChunks;
      chunkSize = chunkSize;
      contentType = contentType;
    };

    streamingInfoMap.put(fileId, info);
    true
  };

  // ストリーミング情報を取得
  public query func getStreamingInfo(fileId: FileId) : async ?StreamingInfo {
    streamingInfoMap.get(fileId)
  };

  // HTTP リクエストハンドラ（ストリーミング再生用）
  public query func http_request(request: HttpRequest) : async HttpResponse {
    // URL からファイルIDを抽出（例: /stream/123）
    let pathParts = Text.split(request.url, #char '/');
    let pathArray = Iter.toArray(pathParts);

    // パスが /stream/{fileId} の形式か確認
    if (pathArray.size() >= 3 and pathArray[1] == "stream") {
      // ファイルIDを解析
      let fileIdText = pathArray[2];
      // Nat へのパース（簡易実装）
      switch (textToNat(fileIdText)) {
        case null {
          return {
            status_code = 400;
            headers = [("Content-Type", "text/plain")];
            body = Text.encodeUtf8("Invalid file ID");
            streaming_strategy = null;
          };
        };
        case (?fileId) {
          // ストリーミング情報を取得
          switch (streamingInfoMap.get(fileId)) {
            case null {
              return {
                status_code = 404;
                headers = [("Content-Type", "text/plain")];
                body = Text.encodeUtf8("File not found");
                streaming_strategy = null;
              };
            };
            case (?info) {
              // 最初のチャンクを返し、Streaming Strategy を設定
              let token: StreamingCallbackToken = {
                fileId = fileId;
                chunkIndex = 0;
                storageCanisterId = info.storageCanisterId;
              };

              return {
                status_code = 200;
                headers = [
                  ("Content-Type", info.contentType),
                  ("Cache-Control", "public, max-age=3600"),
                ];
                body = Blob.fromArray([]); // 最初は空、コールバックで取得
                streaming_strategy = ?#Callback({
                  callback = streamingCallback;
                  token = token;
                });
              };
            };
          };
        };
      };
    };

    // デフォルトレスポンス
    {
      status_code = 404;
      headers = [("Content-Type", "text/plain")];
      body = Text.encodeUtf8("Not found");
      streaming_strategy = null;
    }
  };

  // ストリーミングコールバック
  public query func streamingCallback(token: StreamingCallbackToken) : async ?{
    body: Blob;
    token: ?StreamingCallbackToken;
  } {
    // Storage Canister からチャンクを取得する必要があるが、
    // クエリコールではクロスCanister呼び出しができないため、
    // 事前にキャッシュしておくか、別の方法で実装する必要がある

    // ここでは簡易実装として、次のチャンクのトークンを返す
    switch (streamingInfoMap.get(token.fileId)) {
      case null { null };
      case (?info) {
        let nextChunkIndex = token.chunkIndex + 1;
        if (nextChunkIndex >= info.totalChunks) {
          // 最後のチャンク
          return null;
        };

        let nextToken: StreamingCallbackToken = {
          fileId = token.fileId;
          chunkIndex = nextChunkIndex;
          storageCanisterId = token.storageCanisterId;
        };

        ?{
          body = Blob.fromArray([]); // 実際にはStorage Canisterから取得
          token = ?nextToken;
        }
      };
    }
  };

  // ファイルをストリーミングから削除
  public func unregisterFile(fileId: FileId) : async Bool {
    switch (streamingInfoMap.remove(fileId)) {
      case null { false };
      case (?_) { true };
    }
  };

  // すべてのストリーミング可能なファイルを取得
  public query func listStreamingFiles() : async [FileId] {
    Iter.toArray(streamingInfoMap.keys())
  };

  // ヘルパー関数: Text を Nat に変換
  private func textToNat(text: Text) : ?Nat {
    var num: Nat = 0;
    for (char in text.chars()) {
      let digit = switch (char) {
        case '0' { 0 };
        case '1' { 1 };
        case '2' { 2 };
        case '3' { 3 };
        case '4' { 4 };
        case '5' { 5 };
        case '6' { 6 };
        case '7' { 7 };
        case '8' { 8 };
        case '9' { 9 };
        case _ { return null };
      };
      num := num * 10 + digit;
    };
    ?num
  };
}

import Blob "mo:base/Blob";
import Array "mo:base/Array";
import Nat "mo:base/Nat";
import Text "mo:base/Text";
import Time "mo:base/Time";
import HashMap "mo:base/HashMap";
import Hash "mo:base/Hash";
import Iter "mo:base/Iter";
import Buffer "mo:base/Buffer";

// Storage Canister: チャンク化された動画ファイルを保存
persistent actor StorageCanister {

  type FileId = Nat;
  type ChunkIndex = Nat;

  // チャンクデータ
  type ChunkData = {
    index: ChunkIndex;
    data: Blob;
  };

  // ファイルのチャンク情報
  type FileChunks = {
    fileId: FileId;
    totalChunks: Nat;
    chunks: HashMap.HashMap<ChunkIndex, Blob>;
    uploadedAt: Time.Time;
  };

  // ステート変数
  private stable var stableFileChunks: [(FileId, [(ChunkIndex, Blob)])] = [];
  private stable var stableFileMeta: [(FileId, (Nat, Time.Time))] = []; // (totalChunks, uploadedAt)

  private transient var fileChunksMap = HashMap.HashMap<FileId, HashMap.HashMap<ChunkIndex, Blob>>(10, Nat.equal, Hash.hash);
  private transient var fileMetaMap = HashMap.HashMap<FileId, (Nat, Time.Time)>(10, Nat.equal, Hash.hash);

  // アップグレード時の状態保持
  system func preupgrade() {
    let fileChunksBuffer = Buffer.Buffer<(FileId, [(ChunkIndex, Blob)])>(fileChunksMap.size());
    let fileMetaBuffer = Buffer.Buffer<(FileId, (Nat, Time.Time))>(fileMetaMap.size());

    for ((fileId, chunks) in fileChunksMap.entries()) {
      let chunksArray = Iter.toArray(chunks.entries());
      fileChunksBuffer.add((fileId, chunksArray));
    };

    for ((fileId, meta) in fileMetaMap.entries()) {
      fileMetaBuffer.add((fileId, meta));
    };

    stableFileChunks := Buffer.toArray(fileChunksBuffer);
    stableFileMeta := Buffer.toArray(fileMetaBuffer);
  };

  system func postupgrade() {
    for ((fileId, chunksArray) in stableFileChunks.vals()) {
      let chunks = HashMap.fromIter<ChunkIndex, Blob>(chunksArray.vals(), 10, Nat.equal, Hash.hash);
      fileChunksMap.put(fileId, chunks);
    };

    for ((fileId, meta) in stableFileMeta.vals()) {
      fileMetaMap.put(fileId, meta);
    };

    stableFileChunks := [];
    stableFileMeta := [];
  };

  // ファイルのチャンク保存を開始
  public func initFileStorage(fileId: FileId, totalChunks: Nat) : async Bool {
    switch (fileChunksMap.get(fileId)) {
      case (?_) { false }; // 既に存在する
      case null {
        let chunks = HashMap.HashMap<ChunkIndex, Blob>(totalChunks, Nat.equal, Hash.hash);
        fileChunksMap.put(fileId, chunks);
        fileMetaMap.put(fileId, (totalChunks, Time.now()));
        true
      };
    }
  };

  // チャンクを保存
  public func storeChunk(fileId: FileId, chunkIndex: ChunkIndex, chunkData: Blob) : async Bool {
    switch (fileChunksMap.get(fileId)) {
      case null { false };
      case (?chunks) {
        chunks.put(chunkIndex, chunkData);
        true
      };
    }
  };

  // チャンクを取得
  public query func getChunk(fileId: FileId, chunkIndex: ChunkIndex) : async ?Blob {
    switch (fileChunksMap.get(fileId)) {
      case null { null };
      case (?chunks) {
        chunks.get(chunkIndex)
      };
    }
  };

  // ファイルの全チャンクを取得（ストリーミング用）
  public query func getChunkRange(
    fileId: FileId,
    startIndex: ChunkIndex,
    endIndex: ChunkIndex
  ) : async [?Blob] {
    switch (fileChunksMap.get(fileId)) {
      case null { [] };
      case (?chunks) {
        let range = Buffer.Buffer<?Blob>(endIndex - startIndex + 1);
        var i = startIndex;
        while (i <= endIndex) {
          range.add(chunks.get(i));
          i += 1;
        };
        Buffer.toArray(range)
      };
    }
  };

  // ファイルのチャンク数を取得
  public query func getFileChunkCount(fileId: FileId) : async ?Nat {
    switch (fileMetaMap.get(fileId)) {
      case null { null };
      case (?(totalChunks, _)) { ?totalChunks };
    }
  };

  // ファイルの保存済みチャンク数を取得
  public query func getStoredChunkCount(fileId: FileId) : async Nat {
    switch (fileChunksMap.get(fileId)) {
      case null { 0 };
      case (?chunks) { chunks.size() };
    }
  };

  // すべてのチャンクが保存されているか確認
  public query func isFileComplete(fileId: FileId) : async Bool {
    switch (fileMetaMap.get(fileId)) {
      case null { false };
      case (?(totalChunks, _)) {
        switch (fileChunksMap.get(fileId)) {
          case null { false };
          case (?chunks) { chunks.size() == totalChunks };
        }
      };
    }
  };

  // ファイルを削除
  public func deleteFile(fileId: FileId) : async Bool {
    let chunksRemoved = switch (fileChunksMap.remove(fileId)) {
      case null { false };
      case (?_) { true };
    };

    let metaRemoved = switch (fileMetaMap.remove(fileId)) {
      case null { false };
      case (?_) { true };
    };

    chunksRemoved or metaRemoved
  };

  // ストレージ統計を取得
  public query func getStorageStats() : async {
    totalFiles: Nat;
    totalChunks: Nat;
  } {
    var totalChunks: Nat = 0;
    for ((_, chunks) in fileChunksMap.entries()) {
      totalChunks += chunks.size();
    };

    {
      totalFiles = fileChunksMap.size();
      totalChunks = totalChunks;
    }
  };

  // すべてのファイルIDを取得
  public query func listFileIds() : async [FileId] {
    Iter.toArray(fileChunksMap.keys())
  };
}

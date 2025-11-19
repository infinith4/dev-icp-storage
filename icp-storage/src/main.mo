import Blob "mo:base/Blob";
import Array "mo:base/Array";
import Nat "mo:base/Nat";
import Text "mo:base/Text";
import Time "mo:base/Time";
import HashMap "mo:base/HashMap";
import Hash "mo:base/Hash";
import Iter "mo:base/Iter";
import Buffer "mo:base/Buffer";

persistent actor FileStorage {

  type FileId = Nat;
  type FileName = Text;

  type FileMetadata = {
    id: FileId;
    name: FileName;
    contentType: Text;
    size: Nat;
    uploadedAt: Time.Time;
  };

  type FileData = {
    metadata: FileMetadata;
    content: Blob;
  };

  type ChunkData = {
    index: Nat;
    data: Blob;
  };

  type UploadSession = {
    name: FileName;
    contentType: Text;
    chunks: Buffer.Buffer<ChunkData>;
    uploadedAt: Time.Time;
  };

  private stable var nextFileId: Nat = 0;
  private stable var stableFiles: [(FileId, FileData)] = [];

  private transient var files = HashMap.HashMap<FileId, FileData>(10, Nat.equal, Hash.hash);
  private transient var uploadSessions = HashMap.HashMap<FileId, UploadSession>(10, Nat.equal, Hash.hash);

  // システムのアップグレード時にデータを保持
  system func preupgrade() {
    stableFiles := Iter.toArray(files.entries());
  };

  system func postupgrade() {
    files := HashMap.fromIter<FileId, FileData>(stableFiles.vals(), 10, Nat.equal, Hash.hash);
    stableFiles := [];
  };

  // ファイルをアップロード
  public func uploadFile(name: FileName, contentType: Text, content: Blob) : async FileId {
    let fileId = nextFileId;
    nextFileId += 1;

    let metadata: FileMetadata = {
      id = fileId;
      name = name;
      contentType = contentType;
      size = content.size();
      uploadedAt = Time.now();
    };

    let fileData: FileData = {
      metadata = metadata;
      content = content;
    };

    files.put(fileId, fileData);
    fileId
  };

  // ファイルをダウンロード
  public query func downloadFile(fileId: FileId) : async ?Blob {
    switch (files.get(fileId)) {
      case null { null };
      case (?fileData) { ?fileData.content };
    }
  };

  // チャンク分割ダウンロード
  public query func downloadChunk(fileId: FileId, chunkIndex: Nat, chunkSize: Nat) : async ?Blob {
    switch (files.get(fileId)) {
      case null { null };
      case (?fileData) {
        let content = fileData.content;
        let contentArray = Blob.toArray(content);
        let totalSize = contentArray.size();

        let startIndex = chunkIndex * chunkSize;
        if (startIndex >= totalSize) {
          return null;
        };

        let endIndex = Nat.min(startIndex + chunkSize, totalSize);
        let chunkLength = endIndex - startIndex;

        let chunk = Array.init<Nat8>(chunkLength, 0);
        var i: Nat = 0;
        while (i < chunkLength) {
          chunk[i] := contentArray[startIndex + i];
          i += 1;
        };

        ?Blob.fromArray(Array.freeze(chunk))
      };
    }
  };

  // ファイルのメタデータを取得
  public query func getFileMetadata(fileId: FileId) : async ?FileMetadata {
    switch (files.get(fileId)) {
      case null { null };
      case (?fileData) { ?fileData.metadata };
    }
  };

  // すべてのファイルのメタデータを取得
  public query func listFiles() : async [FileMetadata] {
    let fileArray = Iter.toArray(files.vals());
    Array.map<FileData, FileMetadata>(fileArray, func (fileData) { fileData.metadata })
  };

  // ファイルを削除
  public func deleteFile(fileId: FileId) : async Bool {
    switch (files.remove(fileId)) {
      case null { false };
      case (?_) { true };
    }
  };

  // ストレージ内のファイル数を取得
  public query func getFileCount() : async Nat {
    files.size()
  };

  // チャンクアップロード: セッション開始
  public func startUpload(name: FileName, contentType: Text, totalChunks: Nat) : async FileId {
    let sessionId = nextFileId;
    nextFileId += 1;

    let session: UploadSession = {
      name = name;
      contentType = contentType;
      chunks = Buffer.Buffer<ChunkData>(totalChunks);
      uploadedAt = Time.now();
    };

    uploadSessions.put(sessionId, session);
    sessionId
  };

  // チャンクアップロード: チャンク追加
  public func uploadChunk(sessionId: FileId, chunkIndex: Nat, chunk: Blob) : async Bool {
    switch (uploadSessions.get(sessionId)) {
      case null { false };
      case (?session) {
        session.chunks.add({ index = chunkIndex; data = chunk });
        true
      };
    }
  };

  // チャンクアップロード: 完了
  public func finishUpload(sessionId: FileId) : async ?FileId {
    switch (uploadSessions.get(sessionId)) {
      case null { null };
      case (?session) {
        // チャンクをインデックスでソート
        let chunksArray = Buffer.toArray(session.chunks);
        let sortedChunks = Array.sort<ChunkData>(chunksArray, func(a, b) {
          if (a.index < b.index) { #less }
          else if (a.index > b.index) { #greater }
          else { #equal }
        });

        // すべてのチャンクを結合
        var totalSize: Nat = 0;
        for (chunkData in sortedChunks.vals()) {
          totalSize += chunkData.data.size();
        };

        let combinedArray = Array.init<Nat8>(totalSize, 0);
        var offset: Nat = 0;

        for (chunkData in sortedChunks.vals()) {
          let chunkArray = Blob.toArray(chunkData.data);
          var i: Nat = 0;
          while (i < chunkArray.size()) {
            combinedArray[offset] := chunkArray[i];
            offset += 1;
            i += 1;
          };
        };

        let content = Blob.fromArray(Array.freeze(combinedArray));

        let fileId = sessionId;
        let metadata: FileMetadata = {
          id = fileId;
          name = session.name;
          contentType = session.contentType;
          size = content.size();
          uploadedAt = session.uploadedAt;
        };

        let fileData: FileData = {
          metadata = metadata;
          content = content;
        };

        files.put(fileId, fileData);
        uploadSessions.delete(sessionId);
        ?fileId
      };
    }
  };

  // チャンクアップロード: キャンセル
  public func cancelUpload(sessionId: FileId) : async Bool {
    switch (uploadSessions.get(sessionId)) {
      case null { false };
      case (?_) {
        uploadSessions.delete(sessionId);
        true
      };
    }
  };
}

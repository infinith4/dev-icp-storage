import Blob "mo:base/Blob";
import Array "mo:base/Array";
import Nat "mo:base/Nat";
import Text "mo:base/Text";
import Time "mo:base/Time";
import HashMap "mo:base/HashMap";
import Hash "mo:base/Hash";
import Iter "mo:base/Iter";
import Buffer "mo:base/Buffer";
import Principal "mo:base/Principal";

// Managed Canister: ファイル管理と Storage Canister への割り当てを管理
persistent actor ManagedCanister {

  type FileId = Nat;
  type FileName = Text;
  type GroupId = Nat;
  type CanisterId = Principal;

  // ファイルのメタデータ
  type FileMetadata = {
    id: FileId;
    name: FileName;
    contentType: Text;
    totalSize: Nat;
    groupId: GroupId;
    storageCanisterId: ?CanisterId;
    chunkCount: Nat;
    uploadedAt: Time.Time;
    isComplete: Bool;
  };

  // グループ情報（動画ごとにグループ化）
  type GroupInfo = {
    id: GroupId;
    name: Text;
    storageCanisterIds: [CanisterId];
    totalFiles: Nat;
    createdAt: Time.Time;
  };

  // Storage Canister の情報
  type StorageCanisterInfo = {
    canisterId: CanisterId;
    groupId: GroupId;
    usedSpace: Nat;
    fileCount: Nat;
  };

  // チャンクアップロードセッション
  type UploadSession = {
    fileId: FileId;
    name: FileName;
    contentType: Text;
    groupId: GroupId;
    totalChunks: Nat;
    uploadedChunks: Nat;
    storageCanisterId: ?CanisterId;
    startedAt: Time.Time;
  };

  // ステート変数
  private stable var nextFileId: Nat = 0;
  private stable var nextGroupId: Nat = 0;
  private stable var stableFiles: [(FileId, FileMetadata)] = [];
  private stable var stableGroups: [(GroupId, GroupInfo)] = [];
  private stable var stableStorageCanisters: [(CanisterId, StorageCanisterInfo)] = [];

  private transient var files = HashMap.HashMap<FileId, FileMetadata>(10, Nat.equal, Hash.hash);
  private transient var groups = HashMap.HashMap<GroupId, GroupInfo>(10, Nat.equal, Hash.hash);
  private transient var storageCanisters = HashMap.HashMap<CanisterId, StorageCanisterInfo>(10, Principal.equal, Principal.hash);
  private transient var uploadSessions = HashMap.HashMap<FileId, UploadSession>(10, Nat.equal, Hash.hash);

  // アップグレード時の状態保持
  system func preupgrade() {
    stableFiles := Iter.toArray(files.entries());
    stableGroups := Iter.toArray(groups.entries());
    stableStorageCanisters := Iter.toArray(storageCanisters.entries());
  };

  system func postupgrade() {
    files := HashMap.fromIter<FileId, FileMetadata>(stableFiles.vals(), 10, Nat.equal, Hash.hash);
    groups := HashMap.fromIter<GroupId, GroupInfo>(stableGroups.vals(), 10, Nat.equal, Hash.hash);
    storageCanisters := HashMap.fromIter<CanisterId, StorageCanisterInfo>(stableStorageCanisters.vals(), 10, Principal.equal, Principal.hash);
    stableFiles := [];
    stableGroups := [];
    stableStorageCanisters := [];
  };

  // グループを作成
  public func createGroup(name: Text) : async GroupId {
    let groupId = nextGroupId;
    nextGroupId += 1;

    let group: GroupInfo = {
      id = groupId;
      name = name;
      storageCanisterIds = [];
      totalFiles = 0;
      createdAt = Time.now();
    };

    groups.put(groupId, group);
    groupId
  };

  // Storage Canister を登録
  public func registerStorageCanister(groupId: GroupId, canisterId: CanisterId) : async Bool {
    switch (groups.get(groupId)) {
      case null { false };
      case (?group) {
        let storageInfo: StorageCanisterInfo = {
          canisterId = canisterId;
          groupId = groupId;
          usedSpace = 0;
          fileCount = 0;
        };

        storageCanisters.put(canisterId, storageInfo);

        // グループに Storage Canister を追加
        let updatedGroup: GroupInfo = {
          id = group.id;
          name = group.name;
          storageCanisterIds = Array.append(group.storageCanisterIds, [canisterId]);
          totalFiles = group.totalFiles;
          createdAt = group.createdAt;
        };
        groups.put(groupId, updatedGroup);

        true
      };
    }
  };

  // ファイルアップロードセッションを開始
  public func startFileUpload(
    name: FileName,
    contentType: Text,
    groupId: GroupId,
    totalChunks: Nat
  ) : async ?FileId {
    // グループが存在するか確認
    switch (groups.get(groupId)) {
      case null { null };
      case (?group) {
        // Storage Canister を選択（ラウンドロビンまたは空き容量ベース）
        if (group.storageCanisterIds.size() == 0) {
          return null; // Storage Canister がない場合
        };

        let storageCanisterId = group.storageCanisterIds[0]; // 簡易実装: 最初の Canister を使用

        let fileId = nextFileId;
        nextFileId += 1;

        let session: UploadSession = {
          fileId = fileId;
          name = name;
          contentType = contentType;
          groupId = groupId;
          totalChunks = totalChunks;
          uploadedChunks = 0;
          storageCanisterId = ?storageCanisterId;
          startedAt = Time.now();
        };

        uploadSessions.put(fileId, session);

        let metadata: FileMetadata = {
          id = fileId;
          name = name;
          contentType = contentType;
          totalSize = 0;
          groupId = groupId;
          storageCanisterId = ?storageCanisterId;
          chunkCount = totalChunks;
          uploadedAt = Time.now();
          isComplete = false;
        };

        files.put(fileId, metadata);
        ?fileId
      };
    }
  };

  // チャンクアップロードの進捗を更新
  public func updateUploadProgress(fileId: FileId, uploadedChunks: Nat) : async Bool {
    switch (uploadSessions.get(fileId)) {
      case null { false };
      case (?session) {
        let updatedSession: UploadSession = {
          fileId = session.fileId;
          name = session.name;
          contentType = session.contentType;
          groupId = session.groupId;
          totalChunks = session.totalChunks;
          uploadedChunks = uploadedChunks;
          storageCanisterId = session.storageCanisterId;
          startedAt = session.startedAt;
        };
        uploadSessions.put(fileId, updatedSession);
        true
      };
    }
  };

  // アップロード完了
  public func completeFileUpload(fileId: FileId, totalSize: Nat) : async Bool {
    switch (files.get(fileId)) {
      case null { false };
      case (?metadata) {
        let updatedMetadata: FileMetadata = {
          id = metadata.id;
          name = metadata.name;
          contentType = metadata.contentType;
          totalSize = totalSize;
          groupId = metadata.groupId;
          storageCanisterId = metadata.storageCanisterId;
          chunkCount = metadata.chunkCount;
          uploadedAt = metadata.uploadedAt;
          isComplete = true;
        };
        files.put(fileId, updatedMetadata);
        uploadSessions.delete(fileId);

        // Storage Canister の使用量を更新
        switch (metadata.storageCanisterId) {
          case null { };
          case (?canisterId) {
            switch (storageCanisters.get(canisterId)) {
              case null { };
              case (?info) {
                let updatedInfo: StorageCanisterInfo = {
                  canisterId = info.canisterId;
                  groupId = info.groupId;
                  usedSpace = info.usedSpace + totalSize;
                  fileCount = info.fileCount + 1;
                };
                storageCanisters.put(canisterId, updatedInfo);
              };
            };
          };
        };

        true
      };
    }
  };

  // ファイルのメタデータを取得
  public query func getFileMetadata(fileId: FileId) : async ?FileMetadata {
    files.get(fileId)
  };

  // グループ内のファイル一覧を取得
  public query func listFilesByGroup(groupId: GroupId) : async [FileMetadata] {
    let allFiles = Iter.toArray(files.vals());
    Array.filter<FileMetadata>(allFiles, func (file) { file.groupId == groupId })
  };

  // すべてのファイルを取得
  public query func listAllFiles() : async [FileMetadata] {
    Iter.toArray(files.vals())
  };

  // グループ情報を取得
  public query func getGroupInfo(groupId: GroupId) : async ?GroupInfo {
    groups.get(groupId)
  };

  // すべてのグループを取得
  public query func listGroups() : async [GroupInfo] {
    Iter.toArray(groups.vals())
  };

  // Storage Canister 情報を取得
  public query func getStorageCanisterInfo(canisterId: CanisterId) : async ?StorageCanisterInfo {
    storageCanisters.get(canisterId)
  };

  // グループの Storage Canister 一覧を取得
  public query func listStorageCanistersByGroup(groupId: GroupId) : async [StorageCanisterInfo] {
    let allCanisters = Iter.toArray(storageCanisters.vals());
    Array.filter<StorageCanisterInfo>(allCanisters, func (info) { info.groupId == groupId })
  };

  // ファイルを削除
  public func deleteFile(fileId: FileId) : async Bool {
    switch (files.remove(fileId)) {
      case null { false };
      case (?metadata) {
        uploadSessions.delete(fileId);
        true
      };
    }
  };
}

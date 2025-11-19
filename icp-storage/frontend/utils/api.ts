import { Actor, HttpAgent } from '@dfinity/agent'
import { Principal } from '@dfinity/principal'

// Canister IDの設定（環境変数から取得）
const MANAGED_CANISTER_ID = process.env.NEXT_PUBLIC_MANAGED_CANISTER_ID || ''
const STORAGE_CANISTER_ID = process.env.NEXT_PUBLIC_STORAGE_CANISTER_ID || ''
const STREAMING_CANISTER_ID = process.env.NEXT_PUBLIC_STREAMING_CANISTER_ID || ''

// ローカル開発用の設定
const isLocal = process.env.NODE_ENV !== 'production'
const host = isLocal ? 'http://localhost:4943' : 'https://ic0.app'

// Agent の初期化
const createAgent = async () => {
  const agent = new HttpAgent({ host })

  // ローカル開発時は fetch root key を実行
  if (isLocal) {
    await agent.fetchRootKey()
  }

  return agent
}

// ファイルメタデータの型定義
export interface FileMetadata {
  id: bigint
  name: string
  contentType: string
  totalSize: bigint
  groupId: bigint
  storageCanisterId: Principal | null
  chunkCount: bigint
  uploadedAt: bigint
  isComplete: boolean
}

// グループ情報の型定義
export interface GroupInfo {
  id: bigint
  name: string
  storageCanisterIds: Principal[]
  totalFiles: bigint
  createdAt: bigint
}

// Managed Canister のインターフェース
const managedIdl = ({ IDL }: any) => {
  const FileMetadata = IDL.Record({
    id: IDL.Nat,
    name: IDL.Text,
    contentType: IDL.Text,
    totalSize: IDL.Nat,
    groupId: IDL.Nat,
    storageCanisterId: IDL.Opt(IDL.Principal),
    chunkCount: IDL.Nat,
    uploadedAt: IDL.Int,
    isComplete: IDL.Bool,
  })

  const GroupInfo = IDL.Record({
    id: IDL.Nat,
    name: IDL.Text,
    storageCanisterIds: IDL.Vec(IDL.Principal),
    totalFiles: IDL.Nat,
    createdAt: IDL.Int,
  })

  return IDL.Service({
    createGroup: IDL.Func([IDL.Text], [IDL.Nat], []),
    startFileUpload: IDL.Func(
      [IDL.Text, IDL.Text, IDL.Nat, IDL.Nat],
      [IDL.Opt(IDL.Nat)],
      []
    ),
    completeFileUpload: IDL.Func([IDL.Nat, IDL.Nat], [IDL.Bool], []),
    getFileMetadata: IDL.Func([IDL.Nat], [IDL.Opt(FileMetadata)], ['query']),
    listAllFiles: IDL.Func([], [IDL.Vec(FileMetadata)], ['query']),
    listGroups: IDL.Func([], [IDL.Vec(GroupInfo)], ['query']),
  })
}

// Storage Canister のインターフェース
const storageIdl = ({ IDL }: any) => {
  return IDL.Service({
    initFileStorage: IDL.Func([IDL.Nat, IDL.Nat], [IDL.Bool], []),
    storeChunk: IDL.Func([IDL.Nat, IDL.Nat, IDL.Vec(IDL.Nat8)], [IDL.Bool], []),
    getChunk: IDL.Func([IDL.Nat, IDL.Nat], [IDL.Opt(IDL.Vec(IDL.Nat8))], ['query']),
  })
}

// ファイル一覧を取得
export const listFiles = async (): Promise<FileMetadata[]> => {
  try {
    const agent = await createAgent()
    const actor = Actor.createActor(managedIdl, {
      agent,
      canisterId: MANAGED_CANISTER_ID,
    })

    const files = await actor.listAllFiles()
    return files as FileMetadata[]
  } catch (error) {
    console.error('Failed to list files:', error)
    throw error
  }
}

// グループ一覧を取得
export const listGroups = async (): Promise<GroupInfo[]> => {
  try {
    const agent = await createAgent()
    const actor = Actor.createActor(managedIdl, {
      agent,
      canisterId: MANAGED_CANISTER_ID,
    })

    const groups = await actor.listGroups()
    return groups as GroupInfo[]
  } catch (error) {
    console.error('Failed to list groups:', error)
    throw error
  }
}

// ファイルをアップロード
export const uploadFile = async (
  file: File,
  groupName: string,
  onProgress: (progress: number) => void
): Promise<void> => {
  try {
    const agent = await createAgent()
    const managedActor = Actor.createActor(managedIdl, {
      agent,
      canisterId: MANAGED_CANISTER_ID,
    })

    // 1. グループを作成または既存グループを取得
    const groups = await managedActor.listGroups()
    let groupId: bigint

    const existingGroup = groups.find((g: any) => g.name === groupName)
    if (existingGroup) {
      groupId = existingGroup.id
    } else {
      groupId = await managedActor.createGroup(groupName)
    }

    // 2. ファイルをチャンクに分割
    const chunkSize = 1024 * 1024 * 2 // 2MB
    const totalChunks = Math.ceil(file.size / chunkSize)

    // 3. アップロードセッションを開始
    const fileId = await managedActor.startFileUpload(
      file.name,
      file.type,
      groupId,
      totalChunks
    )

    if (!fileId) {
      throw new Error('Failed to start upload session')
    }

    // 4. Storage Canister に初期化
    const storageActor = Actor.createActor(storageIdl, {
      agent,
      canisterId: STORAGE_CANISTER_ID,
    })

    await storageActor.initFileStorage(fileId, totalChunks)

    // 5. チャンクをアップロード
    for (let i = 0; i < totalChunks; i++) {
      const start = i * chunkSize
      const end = Math.min(start + chunkSize, file.size)
      const chunk = file.slice(start, end)

      const arrayBuffer = await chunk.arrayBuffer()
      const uint8Array = new Uint8Array(arrayBuffer)

      await storageActor.storeChunk(fileId, i, Array.from(uint8Array))

      const progress = ((i + 1) / totalChunks) * 100
      onProgress(progress)
    }

    // 6. アップロード完了を通知
    await managedActor.completeFileUpload(fileId, file.size)
  } catch (error) {
    console.error('Upload failed:', error)
    throw error
  }
}

// ストリーミング用のURLを取得
export const getStreamingUrl = (fileId: number): string => {
  return `${host}/stream/${fileId}?canisterId=${STREAMING_CANISTER_ID}`
}

// ファイルメタデータを取得
export const getFileMetadata = async (fileId: number): Promise<FileMetadata | null> => {
  try {
    const agent = await createAgent()
    const actor = Actor.createActor(managedIdl, {
      agent,
      canisterId: MANAGED_CANISTER_ID,
    })

    const metadata = await actor.getFileMetadata(fileId)
    return metadata ? (metadata as FileMetadata) : null
  } catch (error) {
    console.error('Failed to get file metadata:', error)
    throw error
  }
}

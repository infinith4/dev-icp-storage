import { Actor, HttpAgent } from '@dfinity/agent'
import { Principal } from '@dfinity/principal'
import fs from 'fs'
import ora from 'ora'
import chalk from 'chalk'

const MANAGED_CANISTER_ID = process.env.MANAGED_CANISTER_ID || ''
const STORAGE_CANISTER_ID = process.env.STORAGE_CANISTER_ID || ''
const STREAMING_CANISTER_ID = process.env.STREAMING_CANISTER_ID || ''
const IC_HOST = process.env.IC_HOST || 'http://localhost:4943'
const CHUNK_SIZE = parseInt(process.env.CHUNK_SIZE || '2097152') // 2MB

// Agent の作成
const createAgent = async () => {
  const agent = new HttpAgent({ host: IC_HOST })

  // ローカルネットワークの場合、root key を取得
  if (IC_HOST.includes('localhost') || IC_HOST.includes('127.0.0.1')) {
    await agent.fetchRootKey()
  }

  return agent
}

// Managed Canister の IDL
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
    registerStorageCanister: IDL.Func([IDL.Nat, IDL.Principal], [IDL.Bool], []),
    startFileUpload: IDL.Func(
      [IDL.Text, IDL.Text, IDL.Nat, IDL.Nat],
      [IDL.Opt(IDL.Nat)],
      []
    ),
    completeFileUpload: IDL.Func([IDL.Nat, IDL.Nat], [IDL.Bool], []),
    listGroups: IDL.Func([], [IDL.Vec(GroupInfo)], ['query']),
  })
}

// Storage Canister の IDL
const storageIdl = ({ IDL }: any) => {
  return IDL.Service({
    initFileStorage: IDL.Func([IDL.Nat, IDL.Nat], [IDL.Bool], []),
    storeChunk: IDL.Func([IDL.Nat, IDL.Nat, IDL.Vec(IDL.Nat8)], [IDL.Bool], []),
  })
}

// Streaming Canister の IDL
const streamingIdl = ({ IDL }: any) => {
  return IDL.Service({
    registerFile: IDL.Func(
      [IDL.Nat, IDL.Principal, IDL.Nat, IDL.Nat, IDL.Text],
      [IDL.Bool],
      []
    ),
  })
}

export async function uploadVideo(
  filePath: string,
  groupName: string
): Promise<void> {
  const agent = await createAgent()

  const managedActor = Actor.createActor(managedIdl, {
    agent,
    canisterId: MANAGED_CANISTER_ID,
  })

  const storageActor = Actor.createActor(storageIdl, {
    agent,
    canisterId: STORAGE_CANISTER_ID,
  })

  const streamingActor = Actor.createActor(streamingIdl, {
    agent,
    canisterId: STREAMING_CANISTER_ID,
  })

  // ファイル情報を取得
  const stats = fs.statSync(filePath)
  const fileSize = stats.size
  const fileName = filePath.split(/[\\/]/).pop() || 'unknown'
  const contentType = 'video/mp4' // 簡易実装

  console.log(chalk.cyan(`File: ${fileName}`))
  console.log(chalk.cyan(`Size: ${(fileSize / 1024 / 1024).toFixed(2)} MB`))
  console.log(chalk.cyan(`Group: ${groupName}\n`))

  // 1. グループを作成または取得
  let spinner = ora('Checking group...').start()
  const groups = await managedActor.listGroups()
  let groupId: bigint

  const existingGroup = groups.find((g: any) => g.name === groupName)
  if (existingGroup) {
    groupId = existingGroup.id
    spinner.succeed(`Using existing group: ${groupName} (ID: ${groupId})`)
  } else {
    groupId = await managedActor.createGroup(groupName)

    // Storage Canister を登録
    await managedActor.registerStorageCanister(
      groupId,
      Principal.fromText(STORAGE_CANISTER_ID)
    )

    spinner.succeed(`Created new group: ${groupName} (ID: ${groupId})`)
  }

  // 2. チャンク数を計算
  const totalChunks = Math.ceil(fileSize / CHUNK_SIZE)
  console.log(chalk.cyan(`Total chunks: ${totalChunks}\n`))

  // 3. アップロードセッションを開始
  spinner = ora('Starting upload session...').start()
  const fileId = await managedActor.startFileUpload(
    fileName,
    contentType,
    groupId,
    totalChunks
  )

  if (!fileId || fileId.length === 0) {
    spinner.fail('Failed to start upload session')
    throw new Error('Failed to start upload session')
  }

  spinner.succeed(`Upload session started (File ID: ${fileId})`)

  // 4. Storage Canister を初期化
  spinner = ora('Initializing storage...').start()
  await storageActor.initFileStorage(fileId[0], totalChunks)
  spinner.succeed('Storage initialized')

  // 5. チャンクをアップロード
  const fileBuffer = fs.readFileSync(filePath)
  spinner = ora('Uploading chunks...').start()

  for (let i = 0; i < totalChunks; i++) {
    const start = i * CHUNK_SIZE
    const end = Math.min(start + CHUNK_SIZE, fileSize)
    const chunk = fileBuffer.slice(start, end)

    spinner.text = `Uploading chunks... ${i + 1}/${totalChunks} (${(
      ((i + 1) / totalChunks) *
      100
    ).toFixed(1)}%)`

    await storageActor.storeChunk(fileId[0], i, Array.from(chunk))
  }

  spinner.succeed(`All chunks uploaded (${totalChunks} chunks)`)

  // 6. アップロード完了を通知
  spinner = ora('Completing upload...').start()
  await managedActor.completeFileUpload(fileId[0], fileSize)
  spinner.succeed('Upload marked as complete')

  // 7. Streaming Canister に登録
  spinner = ora('Registering to streaming service...').start()
  await streamingActor.registerFile(
    fileId[0],
    Principal.fromText(STORAGE_CANISTER_ID),
    totalChunks,
    CHUNK_SIZE,
    contentType
  )
  spinner.succeed('Registered to streaming service')

  console.log(chalk.green(`\nFile ID: ${fileId[0]}`))
  console.log(chalk.green(`Streaming URL: ${IC_HOST}/stream/${fileId[0]}?canisterId=${STREAMING_CANISTER_ID}`))
}

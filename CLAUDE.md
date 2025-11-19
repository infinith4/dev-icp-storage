# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

ICP Storage Project V1 is a video file management and streaming application built on the Internet Computer (ICP). The architecture consists of three distinct Motoko canisters with separate responsibilities, a Next.js frontend, and a Node.js CLI batch upload tool.

## Architecture

### Three-Canister System

This project uses a distributed architecture with clear separation of concerns:

1. **Managed Canister** (`icp-storage/src/managed.mo`)
   - Central registry for file metadata and group management
   - Allocates files to Storage Canisters using a 1-to-many relationship
   - Tracks which Storage Canister holds which files
   - Manages upload sessions with chunked file tracking
   - Uses persistent state with preupgrade/postupgrade lifecycle hooks

2. **Storage Canister** (`icp-storage/src/storage.mo`)
   - Stores chunked video data (files are split into 2MB chunks by default)
   - Multiple Storage Canisters can exist per group
   - Managed Canister decides which Storage Canister to use
   - Each file's chunks are stored in a HashMap<ChunkIndex, Blob>

3. **Streaming Canister** (`icp-storage/src/streaming.mo`)
   - Provides HTTP endpoints for video streaming
   - Has 1-to-many relationship with Storage Canisters
   - Implements HTTP request handler and streaming callback mechanism
   - Note: Currently has limitation - query calls cannot make cross-canister calls to fetch chunks

### Critical Data Flow

File upload follows this sequence:
1. Managed Canister creates upload session → returns fileId
2. Storage Canister initializes storage for fileId
3. Client uploads chunks directly to Storage Canister
4. Each chunk upload is tracked in Managed Canister
5. Client calls completeFileUpload on Managed Canister
6. Streaming Canister registers the file for playback

### Frontend Architecture

Next.js App Router application (`icp-storage/frontend/`) with:
- `utils/api.ts`: Central API layer with Candid interface definitions
- Agent creation with local development root key fetching
- Three main components: FileUpload, FileList, VideoPlayer
- Environment-based Canister ID configuration

### Batch Upload Tool

CLI tool (`batch-upload/`) that:
- Uses fluent-ffmpeg for video compression before upload
- Chunks files and uploads via @dfinity/agent
- Registers files in both Managed and Streaming Canisters
- Provides progress tracking with ora spinner

## Development Commands

### Canister Development

```bash
# Start local IC replica (always run from icp-storage/ directory)
cd icp-storage
dfx start --background

# Deploy all canisters
dfx deploy

# Build without deploying
dfx build

# Individual canister builds
dfx build managed
dfx build storage
dfx build streaming

# Check Candid interface
dfx canister call managed listGroups "()"
dfx canister call managed listAllFiles "()"

# Get canister IDs (needed for env setup)
dfx canister id managed
dfx canister id storage
dfx canister id streaming

# Stop local IC
dfx stop
```

### Required Initial Setup After Deploy

After `dfx deploy`, you MUST run these initialization commands:

```bash
# Create a default group
dfx canister call managed createGroup "(\"Default Group\")"

# Register Storage Canister with the group (using group ID 0)
STORAGE_ID=$(dfx canister id storage)
dfx canister call managed registerStorageCanister "(0, principal \"$STORAGE_ID\")"
```

Without these steps, file uploads will fail because there's no group-to-storage mapping.

### Frontend Development

```bash
cd icp-storage/frontend

# Install dependencies
npm install

# Setup environment - MUST be done after dfx deploy
cat > .env.local << EOF
NEXT_PUBLIC_MANAGED_CANISTER_ID=$(cd .. && dfx canister id managed)
NEXT_PUBLIC_STORAGE_CANISTER_ID=$(cd .. && dfx canister id storage)
NEXT_PUBLIC_STREAMING_CANISTER_ID=$(cd .. && dfx canister id streaming)
NODE_ENV=development
EOF

# Run dev server
npm run dev

# Build for production
npm run build
```

### Batch Upload Tool

```bash
cd batch-upload

# Install dependencies
npm install

# Setup environment
cp .env.example .env
# Edit .env with canister IDs

# Build TypeScript
npm run build

# Upload video with compression
npm run dev -- upload -f /path/to/video.mp4 -g "Group Name" --compress

# Upload without compression
npm run dev -- upload -f /path/to/video.mp4 -g "Group Name"

# Compress only
npm run dev -- compress -f input.mp4 -o output.mp4
```

## Key Technical Patterns

### Motoko Persistent State

All canisters use `persistent actor` with stable variables:
- `stable var` for data persistence across upgrades
- `transient var` for runtime HashMaps
- `preupgrade()` converts transient to stable
- `postupgrade()` restores transient from stable

### Chunked Upload Pattern

Files are chunked client-side (default 2MB chunks):
1. Calculate total chunks: `Math.ceil(fileSize / CHUNK_SIZE)`
2. Call `startFileUpload` with total chunk count
3. Call `initFileStorage` on Storage Canister
4. Loop through chunks, calling `storeChunk(fileId, chunkIndex, data)`
5. Call `completeFileUpload` when done

### Agent Configuration

Local development requires fetching root key:
```typescript
const agent = new HttpAgent({ host })
if (isLocal) {
  await agent.fetchRootKey() // ONLY for local development
}
```

### Candid Interface Definitions

The frontend duplicates Candid interfaces in TypeScript (see `frontend/utils/api.ts`). When modifying Motoko canisters, these TypeScript IDL definitions must be manually synchronized.

## Environment Variables

### Frontend (.env.local)
- `NEXT_PUBLIC_MANAGED_CANISTER_ID`
- `NEXT_PUBLIC_STORAGE_CANISTER_ID`
- `NEXT_PUBLIC_STREAMING_CANISTER_ID`
- `NODE_ENV`

### Batch Upload (.env)
- `MANAGED_CANISTER_ID`
- `STORAGE_CANISTER_ID`
- `STREAMING_CANISTER_ID`
- `IC_HOST` (http://localhost:4943 for local, https://ic0.app for mainnet)
- `CHUNK_SIZE` (default: 2097152 = 2MB)
- `FFMPEG_PRESET` (default: medium)
- `FFMPEG_CRF` (default: 23)

## Common Issues

### "Failed to start upload session" / Upload returns null

The most common cause is missing group-to-storage registration. Verify:
```bash
dfx canister call managed listGroups "()"
# Check that group has storageCanisterIds
```

If empty, register the storage canister:
```bash
dfx canister call managed registerStorageCanister "(0, principal \"$(dfx canister id storage)\")"
```

### Streaming doesn't work

Current limitation: Streaming Canister's `streamingCallback` is a query function, which cannot make inter-canister calls to fetch chunks from Storage Canister. The streaming implementation is a placeholder that needs refactoring to either:
- Cache chunks in Streaming Canister
- Use update calls (not queries) for streaming
- Implement a different streaming architecture

### DFX connection issues

Always work from `icp-storage/` directory for dfx commands. Check:
```bash
dfx ping  # Verify IC replica is running
dfx start --background  # Restart if needed
```

### TypeScript type errors in frontend

Candid interfaces in `frontend/utils/api.ts` are manually maintained. After modifying Motoko code, update the corresponding TypeScript IDL definitions.

## Testing Canister Functions

```bash
# Create group and verify
dfx canister call managed createGroup "(\"Test Group\")"
dfx canister call managed listGroups "()"

# Register storage canister
dfx canister call managed registerStorageCanister "(0, principal \"$(dfx canister id storage)\")"

# Verify group has storage
dfx canister call managed getGroupInfo "(0)"

# Test file metadata
dfx canister call managed listAllFiles "()"
dfx canister call managed getFileMetadata "(0)"

# Check storage stats
dfx canister call storage getStorageStats "()"
dfx canister call storage listFileIds "()"
```

## Deployment to Mainnet

See DEPLOYMENT.md for full details. Key differences:
- Add `--network ic` to all dfx commands
- Use `https://ic0.app` as IC_HOST
- Requires cycles wallet configuration
- Frontend environment must use mainnet canister IDs

## Future Architecture Notes

The spec (ICP_STORAGE_PROJECT_V1.md) mentions dynamic Storage Canister generation by Managed Canister. Current implementation requires manual canister creation and registration. To implement this, Managed Canister would need to:
- Create canisters programmatically
- Manage canister lifecycle
- Implement load balancing across multiple Storage Canisters per group

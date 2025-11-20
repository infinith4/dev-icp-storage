# GitHub Actions Workflows

This repository includes comprehensive CI/CD workflows for the ICP Storage Project.

## Workflows Overview

### 1. CI Pipeline (`ci.yml`)

**Trigger:** Push to `main` branch or Pull Requests

**Jobs:**
- **lint-and-build-canisters**: Builds all ICP canisters (managed, storage, streaming)
- **build-frontend**: Validates Next.js frontend build and TypeScript
- **build-batch-upload**: Validates batch upload tool build

**Usage:** Automatically runs on every PR and push to verify build integrity.

### 2. Deploy to ICP Mainnet (`deploy.yml`)

**Trigger:**
- Push to `main` branch (auto-deploy)
- Manual workflow dispatch via GitHub UI

**Jobs:**
- Deploys all canisters to ICP mainnet
- Initializes default group and storage registration
- Outputs canister IDs for frontend configuration

**Required Secrets:**
- `DFX_IDENTITY_PEM`: Your DFX identity PEM file contents

**Setup Instructions:**

1. Generate or export your DFX identity:
```bash
# Create new identity
dfx identity new deploy

# Export identity
dfx identity export deploy > identity.pem
```

2. Add to GitHub Secrets:
   - Go to repository **Settings** → **Secrets and variables** → **Actions**
   - Click **New repository secret**
   - Name: `DFX_IDENTITY_PEM`
   - Value: Paste entire contents of `identity.pem`

3. Ensure identity has cycles for deployment:
```bash
dfx identity use deploy
dfx wallet --network ic balance
```

### 3. Frontend Validation (`frontend.yml`)

**Trigger:** Changes to `icp-storage/frontend/**` files

**Jobs:**
- **validate-frontend**: Runs ESLint, TypeScript checks, and builds
- **lighthouse-audit**: Performance audit on PRs (optional)

**Features:**
- Isolated frontend testing
- Build artifact upload for main branch
- Performance monitoring with Lighthouse

### 4. Batch Upload Tool Validation (`batch-upload.yml`)

**Trigger:** Changes to `batch-upload/**` files

**Jobs:**
- **validate-batch-upload**: TypeScript validation and build
- **test-compression**: Tests FFmpeg video compression functionality

**Features:**
- FFmpeg installation and testing
- Video compression validation
- Build artifact upload

## Environment Configuration

### Canister ID Mock Values

The CI workflows use mock canister IDs for builds. These are placeholder values:

```env
NEXT_PUBLIC_MANAGED_CANISTER_ID=rrkah-fqaaa-aaaaa-aaaaq-cai
NEXT_PUBLIC_STORAGE_CANISTER_ID=ryjl3-tyaaa-aaaaa-aaaba-cai
NEXT_PUBLIC_STREAMING_CANISTER_ID=r7inp-6aaaa-aaaaa-aaabq-cai
```

After deployment, update your local `.env.local` with actual canister IDs from the deployment workflow output.

## Manual Deployment

To manually trigger a deployment:

1. Go to **Actions** tab in GitHub
2. Select **Deploy to ICP Mainnet** workflow
3. Click **Run workflow**
4. Choose environment (mainnet/staging)
5. Click **Run workflow**

The workflow will:
- Deploy all canisters
- Initialize the system (create default group, register storage)
- Output canister IDs in the workflow summary

## Monitoring Deployments

After deployment completes:

1. Check the **Deployment Summary** in the workflow run
2. Copy the canister IDs
3. Update your frontend `.env.local`:

```bash
NEXT_PUBLIC_MANAGED_CANISTER_ID=<managed-canister-id>
NEXT_PUBLIC_STORAGE_CANISTER_ID=<storage-canister-id>
NEXT_PUBLIC_STREAMING_CANISTER_ID=<streaming-canister-id>
```

4. Verify deployment:

```bash
dfx canister --network ic call <managed-canister-id> listGroups "()"
```

## Workflow Status Badges

Add these to your README.md:

```markdown
![CI Pipeline](https://github.com/<username>/<repo>/workflows/CI%20Pipeline/badge.svg)
![Deploy](https://github.com/<username>/<repo>/workflows/Deploy%20to%20ICP%20Mainnet/badge.svg)
![Frontend](https://github.com/<username>/<repo>/workflows/Frontend%20Validation/badge.svg)
![Batch Upload](https://github.com/<username>/<repo>/workflows/Batch%20Upload%20Tool%20Validation/badge.svg)
```

## Troubleshooting

### Deploy fails with "Identity not found"

Ensure `DFX_IDENTITY_PEM` secret is correctly set with full PEM file contents including:
```
-----BEGIN EC PRIVATE KEY-----
...
-----END EC PRIVATE KEY-----
```

### Build fails with "canister not found"

This is expected in CI for frontend builds. Mock canister IDs are used. Actual deployment happens in the deploy workflow.

### FFmpeg not found in batch-upload tests

The workflow installs FFmpeg automatically. If this fails, check Ubuntu package repositories are accessible.

## Security Notes

- **Never commit** `identity.pem` files to the repository
- Use GitHub Environments for production deployments to add approval gates
- Rotate DFX identities periodically
- Monitor cycles balance to prevent deployment failures

## Adding New Workflows

To add custom workflows:

1. Create `.github/workflows/<name>.yml`
2. Follow existing patterns for Node.js/DFX setup
3. Test with `act` locally if possible:
```bash
brew install act
act -j <job-name>
```

## Resources

- [GitHub Actions Documentation](https://docs.github.com/en/actions)
- [DFX CLI Reference](https://internetcomputer.org/docs/current/developer-docs/build/install-upgrade-remove)
- [ICP Deployment Guide](https://internetcomputer.org/docs/current/developer-docs/deploy/overview)

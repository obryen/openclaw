# Fork OpenClaw Repository Plan

## Overview
Create a GitHub fork of the upstream OpenClaw/OpenClaw repository under the user's GitHub account (obryen), synchronize with the latest main branch, and preserve the custom `docs/cli/agent.md` file.

## Current State Analysis
- **Local repository**: Already cloned from upstream (OpenClaw/OpenClaw) with origin pointing to `https://github.com/obryen/openclaw.git` (user's fork)
- **Remote configuration**:
  - `upstream`: `https://github.com/OpenClaw/OpenClaw.git`
  - `origin`: `https://github.com/obryen/openclaw.git`
- **Custom file**: `docs/cli/agent.md` - user wants to keep their version exactly as-is, overwriting upstream changes
- **GitHub username**: obryen (confirmed)

## Step-by-Step Implementation Plan

### Phase 1: Verify and Prepare Local Repository
1. **Check current branch and status** - ensure we're on main branch with clean working tree
2. **Fetch upstream changes** - get latest commits from OpenClaw/OpenClaw
3. **Verify custom file** - confirm `docs/cli/agent.md` matches user's desired version

### Phase 2: Fork Creation (if needed)
1. **Verify fork exists** - check if `https://github.com/obryen/openclaw` already exists
2. **Create fork if missing** - use GitHub API or manual fork via web interface
3. **Update remote URLs** - ensure origin points to user's fork

### Phase 3: Synchronize with Upstream
1. **Merge upstream/main into local main** - rebase or merge to get latest changes
2. **Handle merge conflicts** - especially for `docs/cli/agent.md` (force keep user's version)
3. **Verify integration** - ensure no breaking changes from upstream

### Phase 4: Preserve Custom File
1. **Backup custom file** - temporary copy of `docs/cli/agent.md`
2. **Apply upstream merge** - allow merge to proceed
3. **Restore custom file** - overwrite merged version with user's version
4. **Commit changes** - with appropriate commit message

### Phase 5: Push to User's Fork
1. **Push to origin/main** - update user's fork with synchronized code
2. **Verify remote branch** - confirm changes are reflected on GitHub

### Phase 6: Future Maintenance Strategy
1. **Set up sync workflow** - regular updates from upstream while preserving customizations
2. **Document custom files** - maintain list of files to keep during merges
3. **Create merge helper script** - automate preservation of custom files

## Workflow Diagram

```mermaid
flowchart TD
    A[Start: Local Repo] --> B[Fetch upstream changes]
    B --> C{Merge conflicts?}
    C -->|No| D[Fast-forward merge]
    C -->|Yes| E[Resolve conflicts]
    E --> F[Force keep custom agent.md]
    D --> G[Push to origin]
    F --> G
    G --> H[Verify GitHub fork]
    H --> I[Future: Regular sync]
```

## Risk Mitigation
- **Backup**: Create backup of entire repository before major operations
- **Conflict resolution**: Prioritize user's custom file over upstream changes
- **Testing**: Run basic tests after merge to ensure functionality
- **Rollback plan**: Keep previous commit SHA for easy rollback if issues arise

## Success Criteria
1. User's fork (`github.com/obryen/openclaw`) contains latest upstream code
2. Custom `docs/cli/agent.md` is preserved exactly as user's version
3. Repository is in sync with upstream/main (except for custom file)
4. Future updates can be pulled from upstream while maintaining customizations

## Required Tools/Skills
- Git command line proficiency
- GitHub CLI or API access for fork management
- Basic conflict resolution skills
- Understanding of Git merge strategies

## Next Steps
After user approval, switch to **Code mode** to execute the plan, or provide instructions for manual execution.

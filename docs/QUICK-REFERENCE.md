# SSIS LFS Locking — Quick Reference Card

> Print this or keep it pinned. Covers the 5-step daily workflow, manual CLI, and Copilot CLI commands.

---

## Daily Workflow (The Golden Rule)

```
 PULL  →  LOCK  →  EDIT  →  PUSH  →  UNLOCK
```

### Method 1 — Manual CLI

| Step | Command |
|------|---------|
| **1. Pull** | `git pull` |
| **2. Lock** | `git lfs lock path/to/File.dtsx` |
| **3. Edit** | Open and edit normally (file is now writable) |
| **4. Push** | `git add . && git commit -m "msg" && git push` |
| **5. Unlock** | `git lfs unlock path/to/File.dtsx` |

### Method 2 — GitHub Copilot CLI

| Step | Command |
|------|---------|
| **2. Lock** | `gh copilot suggest "lock path/to/File.dtsx with git lfs"` |
| **3. View locks** | `gh copilot suggest "show all git lfs locks"` |
| **5. Unlock** | `gh copilot suggest "unlock path/to/File.dtsx with git lfs"` |
| **Force unlock** | `gh copilot suggest "force unlock path/to/File.dtsx with git lfs"` |
| **Explain** | `gh copilot explain "git lfs locks --path=path/to/File.dtsx"` |
### Method 3 — Copilot Chat Agent Mode (Visual Studio / VS Code)

Open Copilot Chat → select **Agent** mode → type a natural language prompt. Copilot executes commands for you (with confirmation).

| Step | Agent Mode Prompt |
|------|-------------------|
| **1. Pull** | `Pull the latest changes from origin` |
| **2. Lock** | `Lock path/to/File.dtsx with Git LFS` |
| **3. View locks** | `Show me all active Git LFS locks` |
| **4. Push** | `Stage path/to/File.dtsx, commit with message "msg", and push` |
| **5. Unlock** | `Unlock path/to/File.dtsx with Git LFS` |
| **Force unlock** | `Force unlock path/to/File.dtsx in Git LFS` |
| **Full cycle** | `Pull latest, lock path/to/File.dtsx, and tell me when it's ready` |
| **Diagnose** | `My push is being rejected — help me diagnose` |

> **Key advantage:** Agent Mode _executes_ commands (with approval), chains multi-step workflows, and auto-recovers from errors. See [COPILOT-AGENT-MODE.md](COPILOT-AGENT-MODE.md) for the full guide.
---

## Essential Commands

```bash
# Lock / Unlock
git lfs lock <path>                  # Lock a file
git lfs unlock <path>                # Unlock YOUR file
git lfs unlock <path> --force        # Force-unlock anyone's file

# View Locks
git lfs locks                        # All active locks
git lfs locks --path="<file>"        # Check specific file

# Setup (one-time)
git lfs install                      # Initialise LFS
git config lfs.setlockablereadonly true   # Read-only enforcement
git config lfs.locksverify true      # Verify locks on push

# Diagnostics
git lfs env                          # LFS environment info
git lfs status                       # File statuses
git lfs track                        # Current tracking rules
```

---

## Force-Unlock (when someone is unavailable)

```bash
# 1. Check who holds the lock
git lfs locks --path="path/to/File.dtsx"

# 2. Force-unlock the file
git lfs unlock path/to/File.dtsx --force

# 3. Lock it yourself and continue
git lfs lock path/to/File.dtsx
```

Or with Copilot CLI:
```bash
gh copilot suggest "force unlock path/to/File.dtsx in git lfs"
```

> **Warning:** Force-unlocking can cause data loss if the lock holder has uncommitted changes. Try to contact the developer first.

---

## What If...?

| Situation | What to do |
|-----------|-----------|
| **File is read-only** | Lock it first (that's by design) |
| **Someone else has the lock** | Ask them to unlock, or force-unlock: `git lfs unlock <path> --force` |
| **Team member is unavailable** | Force-unlock: `git lfs unlock <path> --force` then lock it yourself |
| **Forgot to lock before editing** | `git stash` → lock → `git stash pop` → commit → push → unlock |
| **Forgot to unlock after pushing** | Just run `git lfs unlock <path>` |
| **Commit is blocked** | Lock the file, then retry `git commit` |
| **Push is blocked** | Ensure you hold the lock, then retry `git push` |
| **Need to lock multiple files** | Lock each one: `git lfs lock file1.dtsx && git lfs lock file2.dtsx` |

---

## Setup Checklist (one-time per machine)

- [ ] Git 2.30+ installed → `git --version`
- [ ] Git LFS 3.0+ installed → `git lfs version`
- [ ] GitHub CLI 2.0+ installed → `gh --version`
- [ ] Copilot CLI extension installed → `gh extension install github/gh-copilot`
- [ ] Repository cloned
- [ ] LFS initialised → `git lfs install`
- [ ] Config applied → `git config lfs.setlockablereadonly true && git config lfs.locksverify true`
- [ ] Verify: `git config --get lfs.setlockablereadonly` returns `true`
- [ ] `.dtsx` files are read-only → `ls -la packages/*.dtsx`

---

## Repo Setup (first time only)

```bash
# Initial repo setup
git lfs install
git lfs track "*.dtsx" --lockable
git lfs track "*.dtproj" --lockable
git config lfs.setlockablereadonly true
git config lfs.locksverify true
git add .gitattributes && git commit -m "chore: configure LFS locking" && git push

# View all active locks
git lfs locks

# Diagnostics
git lfs env
git lfs track
```

---

## Key Config Values

| Setting | Value | Purpose |
|---------|-------|---------|
| `lfs.setlockablereadonly` | `true` | Files read-only unless locked |
| `lfs.locksverify` | `true` | Push fails unless lock held |
| `.gitattributes` `lockable` flag | on `*.dtsx`, `*.dtproj` | Marks files as lockable |

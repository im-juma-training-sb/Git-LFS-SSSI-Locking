# SSIS LFS Locking — Operational Playbook

> Complete guide for configuring and operating Git LFS exclusive locking on `.dtsx` files using GitHub Enterprise Cloud, managed via the Git CLI or GitHub Copilot CLI.

---

## Table of Contents

1. [Overview & Architecture](#overview--architecture)
2. [Setup (one-time per machine)](#setup-one-time-per-machine)
3. [Daily Workflow](#daily-workflow)
4. [Lock Management & Force-Unlock](#lock-management--force-unlock)
5. [Conflict Resolution](#conflict-resolution)
6. [Branching Strategy Considerations](#branching-strategy-considerations)
7. [Security & Compliance](#security--compliance)

---

## Overview & Architecture

### Why Locking?

SSIS packages (`.dtsx`) are XML-based, but Git cannot produce meaningful three-way merges on them. When two developers edit the same package concurrently, one developer's work is silently lost during merge resolution. **Pessimistic locking** solves this by ensuring only one person can edit a file at a time.

### How It Works — Layer by Layer

```
┌─────────────────────────────────────────────────────────────────────┐
│                    GitHub Enterprise Cloud                          │
│                    ────────────────────                              │
│   LFS Lock API:  POST /locks  │  GET /locks  │  DELETE /locks      │
│   Stores:        { path, owner, id, locked_at }                    │
└──────────────────────────┬──────────────────────────────────────────┘
                           │ HTTPS
┌──────────────────────────┴──────────────────────────────────────────┐
│                       Git LFS Client                                │
│                       ──────────────                                │
│   git lfs lock <path>     → acquires server-side lock               │
│   git lfs unlock <path>   → releases server-side lock               │
│   lfs.setlockablereadonly → removes write permission on disk        │
│   lfs.locksverify         → blocks push unless lock held            │
└──────────────────────────┬──────────────────────────────────────────┘
                           │
┌──────────────────────────┴──────────────────────────────────────────┐
│                  CLI Locking Methods                                │
│                  ───────────────────                                │
│   Method 1 — Manual CLI:                                            │
│     git lfs lock / unlock / locks                                   │
│                                                                     │
│   Method 2 — GitHub Copilot CLI:                                    │
│     gh copilot suggest "lock <file> with git lfs"                   │
│     Translates natural language → git lfs commands                  │
└──────────────────────────┬──────────────────────────────────────────┘
                           │
┌──────────────────────────┴──────────────────────────────────────────┐
│                      Local Guardrails                               │
│                      ────────────────                               │
│   pre-commit hook  → blocks commit on unlocked .dtsx                │
│   pre-push hook    → blocks push on unlocked .dtsx                  │
│   CI workflow      → validates lock compliance on PR                │
└─────────────────────────────────────────────────────────────────────┘
```

### File Permission Flow

```
Clone / Pull                Lock                     Unlock
     │                       │                         │
     ▼                       ▼                         ▼
 *.dtsx → read-only     *.dtsx → writable         *.dtsx → read-only
 (444 on Unix)          (644 on Unix)              (444 on Unix)
 (ReadOnly on Windows)  (Normal on Windows)        (ReadOnly on Windows)
```

---

## Setup (one-time per machine)

> **Who:** Every team member  
> **When:** Once per machine, after cloning the repo  
> **Time:** ~5 minutes

### Prerequisites

| Requirement | How to verify |
|-------------|--------------|
| Git 2.30+ | `git --version` |
| Git LFS 3.0+ | `git lfs version` |
| GitHub CLI 2.0+ | `gh --version` |
| Copilot CLI extension | `gh copilot --version` (install: `gh extension install github/gh-copilot`) |
| Push access to the repo | `git push --dry-run` |
| GHEC with LFS enabled | Check repo Settings → General → Git LFS |

### Setup Steps

```bash
# 1. Clone the repository
git clone https://github.com/<org>/<repo>.git
cd <repo>

# 2. Initialise Git LFS
git lfs install

# 3. Track SSIS packages as lockable (if not already tracked)
git lfs track "*.dtsx" --lockable
git lfs track "*.dtproj" --lockable

# 4. Enforce read-only mode on unlocked files
git config lfs.setlockablereadonly true

# 5. Enable lock verification on push
git config lfs.locksverify true

# 6. Parallel transfers (optional, improves performance)
git config lfs.concurrenttransfers 8

# 7. Pull LFS objects and reset permissions
git lfs pull
git checkout -- '*.dtsx' '*.dtproj'

# 8. Commit and push tracking config (first-time repo setup only)
git add .gitattributes
git commit -m "chore: configure Git LFS locking for SSIS packages"
git push origin main
```

### Verify Configuration

```bash
# Should show *.dtsx and *.dtproj with 'lockable'
cat .gitattributes

# Should return 'true'
git config --get lfs.setlockablereadonly
git config --get lfs.locksverify
```

### Verify File Permissions

Any `.dtsx` file you **don't** hold a lock on should be read-only:

```bash
# macOS/Linux
ls -la packages/*.dtsx
# Should show r--r--r-- (no write permissions)

# Windows PowerShell
Get-ChildItem *.dtsx | Select-Object Name, IsReadOnly
# Should show IsReadOnly = True
```

### What `.gitattributes` Contains

```gitattributes
*.dtsx filter=lfs diff=lfs merge=lfs -text lockable
*.dtproj filter=lfs diff=lfs merge=lfs -text lockable
```

Each flag:
- `filter=lfs` — store in LFS, not the Git object database
- `diff=lfs` — use LFS diff driver
- `merge=lfs` — use LFS merge driver
- `-text` — treat as binary (no line-ending conversion)
- `lockable` — enable the locking API for this pattern

---

## Daily Workflow

> **The Golden Rule:** Pull → Lock → Edit → Push → Unlock. _Always_ in this order.

### Standard Edit Cycle

```
┌───────────┐     ┌──────────┐     ┌──────────┐     ┌──────────┐     ┌────────────┐
│  1. PULL   │ → │  2. LOCK  │ → │  3. EDIT  │ → │  4. PUSH  │ → │  5. UNLOCK  │
│  git pull  │   │ git lfs   │   │  Open in  │   │ Commit &  │   │  git lfs    │
│            │   │   lock    │   │ designer  │   │   push    │   │   unlock    │
└───────────┘     └──────────┘     └──────────┘     └──────────┘     └────────────┘
```

### Method 1 — Manual CLI

| Step | Command |
|------|---------|
| **1. Pull** | `git pull` |
| **2. Lock** | `git lfs lock path/to/MyPackage.dtsx` |
| **3. Edit** | Open and edit normally (file is now writable) |
| **4. Push** | `git add path/to/MyPackage.dtsx && git commit -m "feat: update package" && git push` |
| **5. Unlock** | `git lfs unlock path/to/MyPackage.dtsx` |

**What happens when you lock:**
- The LFS server records the lock (your username + file path)
- The local file permission is changed to writable
- Other developers will see the file as locked (read-only on their machines)

### Method 2 — GitHub Copilot CLI

Use natural language to generate the correct `git lfs` commands (terminal-based):

```bash
# Lock a file
gh copilot suggest "lock the file packages/ETL_DailyRefresh.dtsx with git lfs"

# View all active locks
gh copilot suggest "show all current git lfs locks"

# Check who holds a specific lock
gh copilot suggest "check who has locked packages/ETL_DailyRefresh.dtsx in git lfs"

# Unlock a file
gh copilot suggest "unlock packages/ETL_DailyRefresh.dtsx with git lfs"

# Force-unlock someone else's file
gh copilot suggest "force unlock packages/ETL_DailyRefresh.dtsx with git lfs"

# Explain a command
gh copilot explain "git lfs locks --path=packages/ETL_DailyRefresh.dtsx"
```

> **Tip:** Copilot CLI translates your intent into the correct `git lfs` command and lets you review it before executing.

### Method 3 — Copilot Chat Agent Mode (Visual Studio / VS Code)

Use the Copilot Chat panel in **Agent Mode** to run Git LFS commands with natural language — Copilot executes them directly (with your confirmation), chains multi-step operations, and self-corrects on errors.

#### How to use

1. Open **Copilot Chat** in Visual Studio or VS Code
2. Switch the mode selector to **"Agent"**
3. Type a natural language prompt

#### Example Prompts

| Action | Agent Mode Prompt |
|---|---|
| **Lock a file** | `Lock packages/ETL_DailyRefresh.dtsx with Git LFS` |
| **Unlock a file** | `Unlock packages/ETL_DailyRefresh.dtsx with Git LFS` |
| **Force-unlock** | `Force unlock packages/ETL_DailyRefresh.dtsx in Git LFS` |
| **View all locks** | `Show me all active Git LFS locks in this repository` |
| **Check a specific lock** | `Who has locked packages/ETL_LoadOrders.dtsx?` |
| **Full edit cycle** | `Pull latest, lock packages/ETL_DailyRefresh.dtsx, and let me know when it's ready to edit` |
| **Commit & unlock** | `Stage packages/ETL_DailyRefresh.dtsx, commit with message "feat: update ETL", push, and unlock the file` |
| **Diagnose issues** | `My .dtsx files are writable but I don't hold any locks — fix this` |

> **Key difference from Copilot CLI:** Agent Mode _executes_ commands for you (with approval), chains multi-step workflows, and can recover from errors autonomously. See [COPILOT-AGENT-MODE.md](COPILOT-AGENT-MODE.md) for the full guide.

### Checking Who Holds a Lock

```bash
# All locks
git lfs locks

# Filter to .dtsx only
git lfs locks --path="*.dtsx"

# Check a specific file
git lfs locks --path="path/to/MyPackage.dtsx"
```

### Multi-File Edits

If you need to edit multiple packages:

```bash
# Lock all at once
git lfs lock path/to/Package1.dtsx
git lfs lock path/to/Package2.dtsx
git lfs lock path/to/Package3.dtsx

# Edit all files...

# Commit, push, then unlock all
git add .
git commit -m "feat: update data flows for Q4"
git push

git lfs unlock path/to/Package1.dtsx
git lfs unlock path/to/Package2.dtsx
git lfs unlock path/to/Package3.dtsx
```

### What Happens If You Forget to Lock?

| Scenario | What blocks you | How to fix |
|----------|----------------|------------|
| Try to save in editor | File is read-only on disk | Lock first, then save |
| Try to commit | `pre-commit` hook blocks | Lock, then `git commit` again |
| Try to push | `pre-push` hook + `lfs.locksverify` blocks | Lock, amend commit, push |
| PR check fails | CI workflow reports violation | Lock, amend, force-push |

---

## Lock Management & Force-Unlock

### View All Locks

```bash
# List all active locks
git lfs locks

# Filter by path
git lfs locks --path="*.dtsx"
```

Or with Copilot CLI:
```bash
gh copilot suggest "list all git lfs locks in this repo"
```

### Force-Unlock (when someone is unavailable)

When a team member is out of office, on leave, or otherwise unreachable and their lock is blocking others:

```bash
# 1. Identify who holds the lock
git lfs locks --path="path/to/Package.dtsx"

# 2. Force-unlock the file
git lfs unlock path/to/Package.dtsx --force

# 3. Lock it yourself and continue working
git lfs lock path/to/Package.dtsx
```

Or with Copilot CLI:
```bash
gh copilot suggest "force unlock path/to/Package.dtsx in git lfs"
```

> **Warning:** Force-unlocking can cause data loss if the lock holder has uncommitted changes. Try to contact the developer first. Use `--force` only when the person is genuinely unavailable.

### Stale Lock Cleanup

Run periodically to identify locks held for more than 7 days with no matching commits:

```bash
# List all locks to review for stale entries
git lfs locks

# Force-unlock stale locks
git lfs unlock path/to/StaleFile.dtsx --force
```

---

## Conflict Resolution

### Scenario 1: "Someone Else Has the Lock"

```
$ git lfs lock path/to/Package.dtsx
Lock failed: already locked by alice
```

**Resolution:**
1. Check who holds the lock:
   ```bash
   git lfs locks --path="path/to/Package.dtsx"
   ```
2. Contact the lock owner and ask them to finish + unlock
3. If the owner is unavailable, force-unlock:
   ```bash
   git lfs unlock path/to/Package.dtsx --force
   ```

### Scenario 2: "I Edited Without Locking"

If you've somehow modified a read-only file (e.g., via another editor):

```bash
# Step 1: Stash your changes
git stash

# Step 2: Lock the file
git lfs lock path/to/Package.dtsx

# Step 3: Restore your changes
git stash pop

# Step 4: Continue with commit → push → unlock
```

### Scenario 3: "I Pushed But Forgot to Unlock"

```bash
# Simply unlock after the fact
git lfs unlock path/to/Package.dtsx
```

### Scenario 4: "Two People Edited the Same File on Different Branches"

This should not happen with locks properly configured. If it does:

1. The second developer's push will be rejected by `lfs.locksverify`
2. If it somehow gets through, the PR CI check will flag it
3. Manual merge: one developer's changes must be re-applied on top of the other's

---

## Branching Strategy Considerations

### Important: Locks Are Global

Git LFS locks are **repository-wide**, not branch-specific. If Alice locks `Package.dtsx` on branch `feature-a`, Bob cannot lock it on branch `feature-b`.

### Recommendations

| Strategy | Approach |
|----------|----------|
| **Feature branches** | Lock on your feature branch. Unlock after merging to main. |
| **Short-lived branches** | Preferred — reduces lock contention |
| **Long-running branches** | Avoid. If unavoidable, lock only during active editing sessions. |
| **Trunk-based** | Works well — lock, edit, push to main, unlock |

### Branch Lock Workflow

```bash
# Create feature branch
git checkout -b feature/update-etl-package

# Lock, edit, commit (may lock/unlock multiple times)
git lfs lock src/ETL/Package.dtsx
# ... edit ...
git add . && git commit -m "update ETL package"
git lfs unlock src/ETL/Package.dtsx

# Push and create PR
git push -u origin feature/update-etl-package
# Create PR via GitHub
```

---

## Security & Compliance

### Who Can Lock?

Anyone with **push access** to the repository can acquire and release their own locks.

### Who Can Force-Unlock?

Only users with **push access** can force-unlock using `--force`. Restrict this in practice to:
- Repository admins
- Team leads

### Audit Trail

Every lock/unlock action is logged by the LFS server. GitHub Enterprise Cloud provides:
- **Audit log:** Settings → Audit log → filter for `git_lfs`
- **Git LFS locks endpoint:** `GET /repos/:owner/:repo/git/lfs/locks`

### Data Protection

- Files are **read-only on disk** when not locked — prevents accidental edits
- `lfs.locksverify` prevents pushing changes to lockable files without the lock
- Pre-commit and pre-push hooks add client-side enforcement
- CI workflows provide server-side validation

---

## Appendix: CLI Command Reference

### Manual CLI

```bash
# ─── Locking ─────────────────────────────────────────────
git lfs lock <path>                     # Acquire lock
git lfs unlock <path>                   # Release YOUR lock
git lfs unlock <path> --force           # Release ANY lock (force-unlock)
git lfs locks                           # List all locks
git lfs locks --path="<pattern>"        # Filter locks by path

# ─── Configuration ───────────────────────────────────────
git lfs track "*.dtsx" --lockable       # Track + make lockable
git config lfs.setlockablereadonly true  # Read-only enforcement
git config lfs.locksverify true         # Push-time verification
git lfs track                           # Show current tracking rules

# ─── Diagnostics ─────────────────────────────────────────
git lfs env                             # Show LFS environment
git lfs status                          # Show LFS file status
git lfs ls-files                        # List LFS-tracked files
```

### Copilot CLI

```bash
# ─── Lock / Unlock ───────────────────────────────────────
gh copilot suggest "lock <file> with git lfs"
gh copilot suggest "unlock <file> with git lfs"
gh copilot suggest "force unlock <file> with git lfs"

# ─── View Locks ──────────────────────────────────────────
gh copilot suggest "show all git lfs locks"
gh copilot suggest "check who locked <file> in git lfs"

# ─── Explain Commands ────────────────────────────────────
gh copilot explain "git lfs locks --path=<file>"
gh copilot explain "git config lfs.setlockablereadonly true"
```

### Copilot Chat Agent Mode (Visual Studio / VS Code)

Open Copilot Chat in **Agent Mode** and type:

```text
# ─── Lock / Unlock ───────────────────────────────────────
Lock <file> with Git LFS
Unlock <file> with Git LFS
Force unlock <file> in Git LFS

# ─── View Locks ──────────────────────────────────────────
Show me all active Git LFS locks
Who has locked <file>?

# ─── Multi-step Workflows ────────────────────────────────
Pull latest, lock <file>, and let me know when it's ready
Stage <file>, commit with message "...", push, and unlock

# ─── Diagnostics ─────────────────────────────────────────
Run a full Git LFS health check on this repository
My push is being rejected — help me diagnose
```

> See [COPILOT-AGENT-MODE.md](COPILOT-AGENT-MODE.md) for the full Agent Mode guide with all supported commands.

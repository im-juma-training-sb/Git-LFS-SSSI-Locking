# SSIS LFS Locking — Operational Playbook

> Complete guide for configuring and operating Git LFS exclusive locking on `.dtsx` files using GitHub Enterprise Cloud and the **Git LFS File Locker** VS Code extension by TheArche.

---

## Table of Contents

1. [Overview & Architecture](#overview--architecture)
2. [Phase 1 — Repository Configuration (Admin)](#phase-1--repository-configuration-admin)
3. [Phase 2 — IDE Setup (Every Developer)](#phase-2--ide-setup-every-developer)
4. [Phase 3 — Daily Workflow](#phase-3--daily-workflow)
5. [Lock Management & Administration](#lock-management--administration)
6. [Conflict Resolution](#conflict-resolution)
7. [Branching Strategy Considerations](#branching-strategy-considerations)
8. [Security & Compliance](#security--compliance)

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
│                     VS Code + Extension                             │
│                     ──────────────────                               │
│   Git LFS File Locker (TheArche.git-lfs-file-locker)               │
│   Features:                                                         │
│     • Right-click → Lock / Unlock in Explorer                       │
│     • Activity Bar → "Git LFS" view with all active locks           │
│     • Editor tab → detailed lock table with unlock/reveal actions   │
│     • Auto-refresh of lock state                                    │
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

## Phase 1 — Repository Configuration (Admin)

> **Who:** Team lead or repository admin  
> **When:** Once per repository  
> **Time:** ~5 minutes

### 1.1 Prerequisites

| Requirement | How to verify |
|-------------|--------------|
| Git 2.30+ | `git --version` |
| Git LFS 3.0+ | `git lfs version` |
| Push access to the repo | `git push --dry-run` |
| GHEC with LFS enabled | Check repo Settings → General → Git LFS |

### 1.2 Automated Setup

```bash
# Clone the repository (if not already)
git clone https://github.com/<org>/<repo>.git
cd <repo>

# Copy the configuration files from this project into your repo:
#   .gitattributes
#   .lfsconfig
#   hooks/

# Run the admin setup script
chmod +x scripts/setup.sh
./scripts/setup.sh --admin
```

### 1.3 Manual Setup (Step-by-Step)

If you prefer to configure manually:

```bash
# Step 1: Initialise Git LFS
git lfs install

# Step 2: Track SSIS packages as lockable
git lfs track "*.dtsx" --lockable
git lfs track "*.dtproj" --lockable

# Step 3: Enforce read-only mode
git config lfs.setlockablereadonly true

# Step 4: Enable lock verification on push
git config lfs.locksverify true

# Step 5: Commit and push
git add .gitattributes
git commit -m "chore: configure Git LFS locking for SSIS packages"
git push origin main
```

### 1.4 Verify Configuration

After setup, verify with:

```bash
# Should show *.dtsx and *.dtproj with 'lockable'
cat .gitattributes

# Should return 'true'
git config --get lfs.setlockablereadonly
git config --get lfs.locksverify
```

### 1.5 What `.gitattributes` Contains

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

## Phase 2 — IDE Setup (Every Developer)

> **Who:** Every developer on the team  
> **When:** Once per machine, after cloning the repo  
> **Time:** ~3 minutes

### 2.1 Automated Setup

```bash
chmod +x scripts/setup.sh
./scripts/setup.sh
```

On Windows PowerShell:
```powershell
.\scripts\setup.ps1
```

### 2.2 Install the VS Code Extension

Install **Git LFS File Locker** by TheArche — this is the bridge between the LFS locking API and the VS Code UI.

**Option A — Command line:**
```bash
code --install-extension TheArche.git-lfs-file-locker
```

**Option B — VS Code UI:**
1. Open **Extensions** view (`Ctrl+Shift+X` / `Cmd+Shift+X`)
2. Search: `Git LFS File Locker`
3. Click **Install** on the one by **TheArche**

### 2.3 Verify the Extension

After installing, you should see:

| Feature | Where |
|---------|-------|
| **Lock / Unlock menu items** | Right-click any file in Explorer |
| **Git LFS view** | Activity Bar (left sidebar) — shows all active locks |
| **Lock table** | Click the "Show Active Locks in Editor" icon in the Git LFS view title bar |

### 2.4 Verify LFS Configuration

Run the environment check:
```bash
chmod +x scripts/lfs-admin.sh
./scripts/lfs-admin.sh check
```

Or verify manually:
```bash
git lfs install                                 # Should say "Updated hooks"
git config --get lfs.setlockablereadonly        # Should say "true"
git config --get lfs.locksverify               # Should say "true"
```

### 2.5 Verify File Permissions

Any `.dtsx` file you **don't** hold a lock on should be read-only:

```bash
# macOS/Linux
ls -la *.dtsx
# Should show r--r--r-- (no write permissions)

# Windows PowerShell
Get-ChildItem *.dtsx | Select-Object Name, IsReadOnly
# Should show IsReadOnly = True
```

---

## Phase 3 — Daily Workflow

> **The Golden Rule:** Lock → Edit → Push → Unlock. _Always_ in this order.

### 3.1 Standard Edit Cycle

```
┌───────────┐     ┌──────────┐     ┌──────────┐     ┌──────────┐     ┌────────────┐
│  1. PULL   │ → │  2. LOCK  │ → │  3. EDIT  │ → │  4. PUSH  │ → │  5. UNLOCK  │
│  git pull  │   │Right-click│   │  Open in  │   │ Commit &  │   │ Right-click │
│            │   │ → Lock    │   │ designer  │   │   push    │   │  → Unlock   │
└───────────┘     └──────────┘     └──────────┘     └──────────┘     └────────────┘
```

#### Step 1 — Sync

```bash
git pull
```

This ensures you have the latest lock state and file contents.

#### Step 2 — Lock the File

**Using VS Code (recommended):**
1. Open the **Explorer** sidebar
2. Right-click the `.dtsx` file you want to edit
3. Select **Git LFS: Lock File**
4. The file's permission changes from read-only to writable

**Alternative — terminal:**
```bash
git lfs lock path/to/MyPackage.dtsx
```

**What happens:**
- The LFS server records the lock (your username + file path)
- The local file permission is changed to writable
- Other developers will see the file as locked (read-only on their machines)

#### Step 3 — Edit

Open the `.dtsx` file in your SSIS editor (Visual Studio SSIS Designer, Azure Data Studio, or any compatible tool). The file is now writable because you hold the lock.

#### Step 4 — Commit & Push

**Using VS Code Source Control:**
1. Stage the `.dtsx` file
2. Write a commit message
3. Click **Commit** then **Push** (or use **Commit & Push**)

**Using the terminal:**
```bash
git add path/to/MyPackage.dtsx
git commit -m "feat: add new data flow to MyPackage"
git push
```

The `pre-commit` hook verifies you hold the lock. The `lfs.locksverify` setting double-checks on push.

#### Step 5 — Unlock

**Using VS Code (recommended):**
1. Right-click the `.dtsx` file in Explorer
2. Select **Git LFS: Unlock File**

**Or from the Activity Bar:**
1. Open the **Git LFS** view in the Activity Bar
2. Find your locked file in the list
3. Right-click → **Unlock File**

**Alternative — terminal:**
```bash
git lfs unlock path/to/MyPackage.dtsx
```

### 3.2 Checking Who Holds a Lock

**VS Code — Activity Bar:**
- Click the **Git LFS** icon in the Activity Bar
- The tree view shows all active locks with owner names
- Click the table icon in the title bar for a detailed editor view

**Terminal:**
```bash
git lfs locks                           # All locks
git lfs locks --path="*.dtsx"          # Filter to .dtsx only
```

**Script:**
```bash
./scripts/lfs-admin.sh locks
./scripts/lfs-admin.sh locks --user "alice"
```

### 3.3 Multi-File Edits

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

### 3.4 What Happens If You Forget to Lock?

| Scenario | What blocks you | How to fix |
|----------|----------------|------------|
| Try to save in editor | File is read-only on disk | Lock first, then save |
| Try to commit | `pre-commit` hook blocks | Lock, then `git commit` again |
| Try to push | `pre-push` hook + `lfs.locksverify` blocks | Lock, amend commit, push |
| PR check fails | CI workflow reports violation | Lock, amend, force-push |

---

## Lock Management & Administration

### View All Locks

```bash
# Script with formatted output
./scripts/lfs-admin.sh locks

# Detailed audit report
./scripts/lfs-admin.sh status

# Save report to file
./scripts/lfs-admin.sh status --output report.txt
```

### Force-Unlock (Admin Only)

When a developer is unavailable and blocking others:

```bash
# Unlock a specific file
./scripts/lfs-admin.sh unlock path/to/Package.dtsx

# Or directly:
git lfs unlock path/to/Package.dtsx --force

# Unlock all files held by a specific user
./scripts/lfs-admin.sh unlock --user "alice"

# Nuclear option — unlock everything
./scripts/lfs-admin.sh unlock --all
```

> **Warning:** Force-unlocking can cause data loss if the lock holder has uncommitted changes. Contact the developer first if possible.

### Stale Lock Cleanup

Run periodically to identify locks held for more than 7 days with no matching commits:

```bash
# Report only (no changes)
./scripts/lfs-admin.sh cleanup --dry-run

# Interactive cleanup
./scripts/lfs-admin.sh cleanup
```

---

## Conflict Resolution

### Scenario 1: "Someone Else Has the Lock"

```
$ git lfs lock path/to/Package.dtsx
Lock failed: already locked by alice
```

**Resolution:**
1. Check the Git LFS view in VS Code Activity Bar to confirm who holds it
2. Contact the lock owner and ask them to finish + unlock
3. If the owner is unavailable, an admin can force-unlock:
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

## Appendix: Extension Command Reference

The **Git LFS File Locker** extension by TheArche provides:

| Action | How to access |
|--------|--------------|
| Lock a file | Right-click file in Explorer → **Git LFS: Lock File** |
| Unlock a file | Right-click file in Explorer → **Git LFS: Unlock File** |
| View all locks | Click **Git LFS** in the Activity Bar |
| Detailed lock table | Click "Show Active Locks in Editor" icon in Git LFS view title |
| Unlock from lock view | Right-click locked file in Git LFS view → **Unlock** |
| Reveal locked file | Right-click locked file in Git LFS view → **Reveal in Explorer** |
| Refresh lock list | Click refresh icon in Git LFS view title bar |

## Appendix: CLI Command Reference

```bash
# ─── Locking ─────────────────────────────────────────────
git lfs lock <path>                     # Acquire lock
git lfs unlock <path>                   # Release YOUR lock
git lfs unlock <path> --force           # Release ANY lock (admin)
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

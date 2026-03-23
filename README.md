# SSIS Package Locking Solution — Git LFS Exclusive Locks

> **Prevent merge conflicts on binary `.dtsx` files using Git LFS exclusive locking on GitHub Enterprise Cloud (GHEC), managed via the Git CLI or GitHub Copilot CLI.**

---

## Problem Statement

SSIS packages (`.dtsx`) are XML-based but effectively **binary** in merge behavior — Git cannot meaningfully merge concurrent edits. When two developers modify the same package simultaneously, one developer's work is inevitably lost during conflict resolution.

## Solution Overview

This project implements a **pessimistic locking** workflow:

| Layer | Technology | Purpose |
|-------|-----------|---------|
| **Server** | GitHub Enterprise Cloud | Hosts the LFS lock API |
| **Transport** | Git LFS | Tracks `.dtsx` as large files, provides lock/unlock API |
| **Enforcement** | `.gitattributes` + `lfs.setlockablereadonly` | Makes files read-only unless explicitly locked |
| **Locking** | Git LFS CLI / GitHub Copilot CLI (`gh copilot`) | Lock, unlock, and inspect lock state |
| **CI** | GitHub Actions workflow | Validates lock compliance on PRs |

## Project Structure

```
lfs-locking-ssis-solution/
├── README.md                       # This file
├── .gitattributes                  # LFS tracking + lockable rules
├── .lfsconfig                      # LFS configuration notes
├── docs/
│   ├── PLAYBOOK.md                 # Full operational playbook
│   ├── COPILOT-AGENT-MODE.md       # Copilot Chat Agent Mode guide
│   ├── TROUBLESHOOTING.md          # Common issues & fixes
│   └── QUICK-REFERENCE.md         # One-page cheat sheet
├── packages/                       # Sample SSIS packages for testing
└── .github/
    └── workflows/
        └── lfs-lock-validation.yml # CI lock compliance check
```

---

## Setup (one-time per machine)

Every team member runs these steps once after cloning the repo.

### Prerequisites

| Requirement | How to verify |
|-------------|--------------|
| Git 2.30+ | `git --version` |
| Git LFS 3.0+ | `git lfs version` |
| GitHub CLI 2.0+ | `gh --version` |
| Copilot CLI extension | `gh copilot --version` (install: `gh extension install github/gh-copilot`) |
| Push access to the repo | `git push --dry-run` |
| GHEC with LFS enabled | Check repo Settings → General → Git LFS |

### Steps

```bash
# 1. Clone the repo
git clone https://github.com/<org>/<repo>.git
cd <repo>

# 2. Initialise Git LFS
git lfs install

# 3. Track SSIS files as lockable (if not already tracked)
git lfs track "*.dtsx" --lockable
git lfs track "*.dtproj" --lockable

# 4. Enforce read-only on unlocked files
git config lfs.setlockablereadonly true

# 5. Block pushes unless lock is held
git config lfs.locksverify true

# 6. Parallel transfers (optional, improves performance)
git config lfs.concurrenttransfers 8

# 7. Pull LFS objects and reset permissions
git lfs pull
git checkout -- '*.dtsx' '*.dtproj'

# 8. Commit and push the tracking config (first-time repo setup only)
git add .gitattributes
git commit -m "chore: configure Git LFS locking for SSIS packages"
git push
```

After setup, all `.dtsx` / `.dtproj` files should be **read-only** (`r--r--r--`):
```bash
ls -la packages/   # Verify read-only permissions
```

---

## Daily Workflow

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

Use natural language via `gh copilot suggest` or `gh copilot explain`:

| Step | Command |
|------|---------|
| **2. Lock** | `gh copilot suggest "lock the file packages/ETL_DailyRefresh.dtsx with git lfs"` |
| **3. View locks** | `gh copilot suggest "show all current git lfs locks"` |
| **5. Unlock** | `gh copilot suggest "unlock packages/ETL_DailyRefresh.dtsx with git lfs"` |
| **Force unlock** | `gh copilot suggest "force unlock packages/ETL_DailyRefresh.dtsx with git lfs"` |
| **Explain** | `gh copilot explain "git lfs locks --path=packages/ETL_DailyRefresh.dtsx"` |

> **Tip:** Copilot CLI translates your intent into the correct `git lfs` command and lets you review before executing.

### Method 3 — Copilot Chat Agent Mode (Visual Studio / VS Code)

Open the **Copilot Chat** panel, switch to **Agent** mode, and type natural language prompts. Unlike Methods 1 and 2, Agent Mode **executes commands for you** (with your confirmation), chains multi-step workflows, and auto-recovers from errors.

| Action | Agent Mode Prompt |
|---|---|
| **Lock** | `Lock packages/ETL_DailyRefresh.dtsx with Git LFS` |
| **Unlock** | `Unlock packages/ETL_DailyRefresh.dtsx with Git LFS` |
| **Force unlock** | `Force unlock packages/ETL_DailyRefresh.dtsx in Git LFS` |
| **View locks** | `Show me all active Git LFS locks in this repository` |
| **Full edit cycle** | `Pull latest, lock packages/ETL_DailyRefresh.dtsx, and let me know when it's ready to edit` |
| **Commit & unlock** | `Stage, commit with message "feat: update ETL", push, and unlock packages/ETL_DailyRefresh.dtsx` |
| **Diagnose issues** | `My push is being rejected — help me diagnose` |
| **Full LFS setup** | `Set up Git LFS locking for all .dtsx files with read-only enforcement` |

> See [docs/COPILOT-AGENT-MODE.md](docs/COPILOT-AGENT-MODE.md) for the full Agent Mode guide with all supported commands, advanced scenarios, and tips.

---

## Lock Management Commands

```bash
# ─── View Locks ──────────────────────────────────────────
git lfs locks                           # All active locks
git lfs locks --path="path/to/file"     # Check a specific file

# ─── Unlock ─────────────────────────────────────────────
git lfs unlock path/to/File.dtsx        # Unlock YOUR file
git lfs unlock path/to/File.dtsx --force  # Force-unlock anyone's file

# ─── Diagnostics ────────────────────────────────────────
git lfs env                             # LFS environment info
git lfs status                          # File statuses
git lfs track                           # Current tracking rules
git config --get lfs.setlockablereadonly # Should return: true
git config --get lfs.locksverify        # Should return: true
```

---

## Force-Unlock (when someone is unavailable)

When a team member is out and their lock is blocking others:

```bash
# 1. Identify who holds the lock
git lfs locks --path="path/to/File.dtsx"

# 2. Force-unlock the file
git lfs unlock path/to/File.dtsx --force

# 3. Lock it yourself and continue
git lfs lock path/to/File.dtsx
```

> **Warning:** Force-unlocking can cause data loss if the lock holder has uncommitted changes. Try to contact the developer first. Use `--force` only when the person is genuinely unavailable.

You can also use Copilot CLI:
```bash
gh copilot suggest "force unlock the file packages/ETL_DailyRefresh.dtsx in git lfs"
```

---

## What If...?

| Situation | What to do |
|-----------|-----------|
| **File is read-only** | Lock it first — that's by design |
| **Someone else has the lock** | Ask them to unlock, or force-unlock: `git lfs unlock <path> --force` |
| **Team member is unavailable** | Force-unlock: `git lfs unlock <path> --force` then lock it yourself |
| **Forgot to lock before editing** | `git stash` → lock → `git stash pop` → commit → push → unlock |
| **Forgot to unlock after pushing** | `git lfs unlock <path>` |
| **Need to lock multiple files** | `git lfs lock file1.dtsx && git lfs lock file2.dtsx` |

---

## Requirements

| Component | Minimum Version |
|-----------|----------------|
| Git | 2.30+ |
| Git LFS | 3.0+ |
| GitHub CLI (`gh`) | 2.0+ |
| Copilot CLI extension | Latest (`gh extension install github/gh-copilot`) |
| GitHub Enterprise Cloud | ✓ (LFS Locking API enabled) |

## Further Reading

- [docs/PLAYBOOK.md](docs/PLAYBOOK.md) — Full operational playbook with architecture details
- [docs/COPILOT-AGENT-MODE.md](docs/COPILOT-AGENT-MODE.md) — Using Copilot Chat Agent Mode in Visual Studio / VS Code
- [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) — Common issues with solutions
- [docs/QUICK-REFERENCE.md](docs/QUICK-REFERENCE.md) — Printable one-page cheat sheet

## License

Internal use — adjust per your organization's policy.

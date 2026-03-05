# SSIS Package Locking Solution — Git LFS Exclusive Locks

> **Prevent merge conflicts on binary `.dtsx` files using Git LFS exclusive locking on GitHub Enterprise Cloud (GHEC), enforced through the [Git LFS File Locker](https://marketplace.visualstudio.com/items?itemName=TheArche.git-lfs-file-locker) extension for VS Code.**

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
| **IDE** | VS Code + [Git LFS File Locker](https://marketplace.visualstudio.com/items?itemName=TheArche.git-lfs-file-locker) by TheArche | Right-click lock/unlock in Explorer, Activity Bar lock view |
| **CI** | GitHub Actions workflow | Validates lock compliance on PRs |

## Project Structure

```
lfs-locking-ssis-solution/
├── README.md                       # This file
├── .gitattributes                  # LFS tracking + lockable rules
├── .lfsconfig                      # LFS configuration notes
├── docs/
│   ├── PLAYBOOK.md                 # Full operational playbook
│   ├── TROUBLESHOOTING.md          # Common issues & fixes
│   └── QUICK-REFERENCE.md         # One-page cheat sheet
├── packages/                       # Sample SSIS packages for testing
└── .github/
    └── workflows/
        └── lfs-lock-validation.yml # CI lock compliance check
```

---

## Admin Setup (one-time per repository)

Run these commands once when setting up the repo:

```bash
# 1. Initialise Git LFS
git lfs install

# 2. Track SSIS files as lockable
git lfs track "*.dtsx" --lockable
git lfs track "*.dtproj" --lockable

# 3. Enforce read-only on unlocked files (local config — each dev must run this)
git config lfs.setlockablereadonly true

# 4. Block pushes unless lock is held
git config lfs.locksverify true

# 5. Parallel transfers (optional, improves performance)
git config lfs.concurrenttransfers 8

# 6. Commit and push the tracking config
git add .gitattributes
git commit -m "chore: configure Git LFS locking for SSIS packages"
git push
```

---

## Developer Setup (each team member, once per machine)

```bash
# 1. Clone the repo
git clone https://github.com/<org>/<repo>.git
cd <repo>

# 2. Initialise LFS locally
git lfs install

# 3. Apply local enforcement settings
git config lfs.setlockablereadonly true
git config lfs.locksverify true
git config lfs.concurrenttransfers 8

# 4. Pull LFS objects and reset permissions
git lfs pull
git checkout -- '*.dtsx' '*.dtproj'

# 5. Install the VS Code extension
code --install-extension TheArche.git-lfs-file-locker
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

| Step | VS Code (recommended) | Terminal |
|------|----------------------|----------|
| **1. Pull** | Source Control → `...` → Pull | `git pull` |
| **2. Lock** | Right-click `.dtsx` → **Git LFS: Lock File** | `git lfs lock path/to/File.dtsx` |
| **3. Edit** | Open and edit normally (file is now writable) | — |
| **4. Push** | Source Control → Stage → Commit → Push | `git add . && git commit -m "msg" && git push` |
| **5. Unlock** | Right-click `.dtsx` → **Git LFS: Unlock File** | `git lfs unlock path/to/File.dtsx` |

---

## Lock Management Commands

```bash
# ─── View Locks ──────────────────────────────────────────
git lfs locks                           # All active locks
git lfs locks --path="path/to/file"     # Check a specific file

# ─── Unlock ─────────────────────────────────────────────
git lfs unlock path/to/File.dtsx        # Unlock YOUR file
git lfs unlock path/to/File.dtsx --force  # Admin: force-unlock anyone's file

# ─── Diagnostics ────────────────────────────────────────
git lfs env                             # LFS environment info
git lfs status                          # File statuses
git lfs track                           # Current tracking rules
git config --get lfs.setlockablereadonly # Should return: true
git config --get lfs.locksverify        # Should return: true
```

---

## What If...?

| Situation | What to do |
|-----------|-----------|
| **File is read-only** | Lock it first — that's by design |
| **Someone else has the lock** | Ask them to unlock, or admin: `git lfs unlock <path> --force` |
| **Forgot to lock before editing** | `git stash` → lock → `git stash pop` → commit → push → unlock |
| **Forgot to unlock after pushing** | `git lfs unlock <path>` |
| **Need to lock multiple files** | `git lfs lock file1.dtsx && git lfs lock file2.dtsx` |

---

## VS Code Extension Quick Reference

| Action | How |
|--------|-----|
| Lock file | Right-click in Explorer → **Git LFS: Lock File** |
| Unlock file | Right-click in Explorer → **Git LFS: Unlock File** |
| View all locks | Activity Bar → **Git LFS** view |
| Lock detail table | Git LFS view → click table icon in title bar |
| Refresh locks | Git LFS view → click refresh icon |

---

## Requirements

| Component | Minimum Version |
|-----------|----------------|
| Git | 2.30+ |
| Git LFS | 3.0+ |
| VS Code | 1.80+ |
| Git LFS File Locker (TheArche) | Latest (`TheArche.git-lfs-file-locker`) |
| GitHub Enterprise Cloud | ✓ (LFS Locking API enabled) |

## Further Reading

- [docs/PLAYBOOK.md](docs/PLAYBOOK.md) — Full operational playbook with architecture details
- [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) — 25+ common issues with solutions
- [docs/QUICK-REFERENCE.md](docs/QUICK-REFERENCE.md) — Printable one-page cheat sheet

## License

Internal use — adjust per your organization's policy.

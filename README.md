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
| **Guardrails** | Git hooks + CI checks | Prevents pushes of unlocked files |

## Project Structure

```
lfs-locking-ssis-solution/
├── README.md                       # This file
├── .gitattributes                  # LFS tracking + lockable rules
├── .lfsconfig                      # LFS server configuration
├── docs/
│   ├── PLAYBOOK.md                 # Full 3-phase operational playbook
│   ├── TROUBLESHOOTING.md          # Common issues & fixes
│   └── QUICK-REFERENCE.md          # One-page cheat sheet
├── scripts/
│   ├── setup.sh                    # Unified setup (bash) — admin & developer
│   ├── setup.ps1                   # Unified setup (PowerShell)
│   └── lfs-admin.sh                # Management tool (check, locks, unlock, status, cleanup)
├── hooks/
│   ├── pre-commit                  # Block commits on unlocked .dtsx
│   └── pre-push                    # Block pushes on unlocked .dtsx
└── .github/
    └── workflows/
        └── lfs-lock-validation.yml # CI lock compliance check
```

## Quick Start

### For Admins / Tech Leads (one-time)

```bash
chmod +x scripts/setup.sh
./scripts/setup.sh --admin
```

### For Developers (each team member)

```bash
chmod +x scripts/setup.sh
./scripts/setup.sh
```

Then install the **Git LFS File Locker** extension by TheArche in VS Code:
```
code --install-extension TheArche.git-lfs-file-locker
```

### Daily Workflow

1. **Pull** latest changes
2. **Right-click → Git LFS: Lock File** on the `.dtsx` in VS Code Explorer
3. **Edit** the package (the file becomes writable once locked)
4. **Commit & Push** via VS Code Source Control or terminal
5. **Right-click → Git LFS: Unlock File** (or use the Git LFS Activity Bar view)

See [docs/PLAYBOOK.md](docs/PLAYBOOK.md) for the full operational guide.

## Requirements

| Component | Minimum Version |
|-----------|----------------|
| Git | 2.30+ |
| Git LFS | 3.0+ |
| VS Code | 1.80+ |
| Git LFS File Locker (TheArche) | Latest (`TheArche.git-lfs-file-locker`) |
| GitHub Enterprise Cloud | ✓ (LFS Locking API enabled) |

## License

Internal use — adjust per your organization's policy.

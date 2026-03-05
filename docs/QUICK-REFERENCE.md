# SSIS LFS Locking — Quick Reference Card

> Print this or keep it pinned. Covers the 5-step daily workflow and common commands.

---

## Daily Workflow (The Golden Rule)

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

## VS Code Extension Actions

| Action | How |
|--------|-----|
| Lock file | Right-click in Explorer → **Git LFS: Lock File** |
| Unlock file | Right-click in Explorer → **Git LFS: Unlock File** |
| View all locks | Activity Bar → **Git LFS** view |
| Lock detail table | Git LFS view → click table icon in title bar |
| Refresh locks | Git LFS view → click refresh icon |

---

## Essential Commands

```bash
# Lock / Unlock
git lfs lock <path>                  # Lock a file
git lfs unlock <path>                # Unlock YOUR file
git lfs unlock <path> --force        # Admin: force-unlock anyone's file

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

## What If...?

| Situation | What to do |
|-----------|-----------|
| **File is read-only** | Lock it first (that's by design) |
| **Someone else has the lock** | Ask them to unlock, or admin: `git lfs unlock <path> --force` |
| **Forgot to lock before editing** | `git stash` → lock → `git stash pop` → commit → push → unlock |
| **Forgot to unlock after pushing** | Just run `git lfs unlock <path>` |
| **Commit is blocked** | Lock the file, then retry `git commit` |
| **Push is blocked** | Ensure you hold the lock, then retry `git push` |
| **Need to lock multiple files** | Lock each one: `git lfs lock file1.dtsx && git lfs lock file2.dtsx` |

---

## Setup Checklist (New Developer)

- [ ] Git 2.30+ installed → `git --version`
- [ ] Git LFS 3.0+ installed → `git lfs version`
- [ ] Repository cloned
- [ ] LFS initialised → `git lfs install`
- [ ] Config applied → `git config lfs.setlockablereadonly true && git config lfs.locksverify true`
- [ ] VS Code extension installed → `code --install-extension TheArche.git-lfs-file-locker`
- [ ] Verify: `git config --get lfs.setlockablereadonly` returns `true`
- [ ] `.dtsx` files are read-only → `ls -la *.dtsx`

---

## Admin Cheat Sheet

```bash
# Initial repo setup
git lfs install
git lfs track "*.dtsx" --lockable
git lfs track "*.dtproj" --lockable
git config lfs.setlockablereadonly true
git config lfs.locksverify true
git add .gitattributes && git commit -m "chore: configure LFS locking" && git push

# Force-unlock a specific file
git lfs unlock path/to/File.dtsx --force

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

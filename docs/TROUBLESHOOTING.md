# SSIS LFS Locking — Troubleshooting Guide

> Solutions for common issues when using Git LFS exclusive locking via the CLI or GitHub Copilot CLI.

---

## Table of Contents

- [Installation & Setup Issues](#installation--setup-issues)
- [Locking Issues](#locking-issues)
- [Permission Issues](#permission-issues)
- [Commit & Push Issues](#commit--push-issues)
- [Network & Authentication Issues](#network--authentication-issues)
- [Force-Unlock Procedures](#force-unlock-procedures)
- [Recovery Procedures](#recovery-procedures)

---

## Installation & Setup Issues

### "Git LFS is not installed"

**Symptom:** `git lfs version` returns "command not found"

**Fix:**
```bash
# macOS
brew install git-lfs

# Ubuntu/Debian
sudo apt-get install git-lfs

# Windows (with Chocolatey)
choco install git-lfs

# Then initialise
git lfs install
```

### "GitHub CLI is not installed"

**Symptom:** `gh --version` returns "command not found"

**Fix:**
```bash
# macOS
brew install gh

# Ubuntu/Debian
sudo apt-get install gh

# Windows (with Chocolatey)
choco install gh

# Then authenticate
gh auth login --scopes "repo"
```

### "Copilot CLI extension is not installed"

**Symptom:** `gh copilot --version` returns "unknown command"

**Fix:**
```bash
gh extension install github/gh-copilot
```

### ".dtsx files are not marked as lockable"

**Symptom:** `.dtsx` files are not lockable

**Fix:**
```bash
git lfs track "*.dtsx" --lockable
git add .gitattributes
git commit -m "fix: add lockable flag to .dtsx tracking"
git push
```

### "lfs.setlockablereadonly is not set"

**Symptom:** `.dtsx` files are writable even when not locked

**Fix:**
```bash
git config lfs.setlockablereadonly true

# Force re-checkout to apply permissions
git checkout -- '*.dtsx'
```

### Git hooks not installed

**Symptom:** Commits of unlocked files are not blocked

**Fix:**
```bash
# No scripts needed — configure Git directly:
git config lfs.setlockablereadonly true
git config lfs.locksverify true
git checkout -- '*.dtsx' '*.dtproj'
```

---

## Locking Issues

### "Lock failed: already locked by \<user\>"

**Symptom:** Cannot lock a file because someone else holds the lock

**Resolution:**
1. Check who holds it:
   ```bash
   git lfs locks --path="path/to/file.dtsx"
   ```

2. Contact the lock owner and ask them to unlock.

3. If they're unavailable, force-unlock:
   ```bash
   git lfs unlock path/to/file.dtsx --force
   ```

Or with Copilot CLI:
```bash
gh copilot suggest "force unlock path/to/file.dtsx with git lfs"
```

### "Lock failed: not allowed" / 403 error

**Symptom:** Lock command returns a permission error

**Causes & fixes:**
| Cause | Fix |
|-------|-----|
| No push access | Ask a repo admin to grant push access |
| LFS not enabled on repo | Enable Git LFS in repo Settings → General |
| Token expired | Re-authenticate: `git credential reject` then retry |
| GHEC LFS locking not enabled | Contact GitHub Enterprise admin |

### "I can't see anyone else's locks"

**Symptom:** `git lfs locks` returns empty but others say they have locks

**Fix:**
```bash
# Ensure you're connected to the remote
git fetch origin

# Locks are server-side — verify network connectivity
git lfs locks
```

If still empty, check authentication (the LFS locks API requires push-level credentials).

### Lock acquired but file is still read-only

**Symptom:** After running `git lfs lock`, the file is still read-only on disk

**Fix:**
```bash
# Force re-checkout of the specific file
git checkout -- path/to/file.dtsx

# Or re-checkout all lockable files
git lfs checkout
```

---

## Permission Issues

### "Permission denied" when saving in editor

**Symptom:** Editor says the file is read-only when you try to save

**Cause:** You haven't locked the file. This is the expected behavior.

**Fix:**
```bash
git lfs lock path/to/file.dtsx
```

Or with Copilot CLI:
```bash
gh copilot suggest "lock path/to/file.dtsx with git lfs"
```

### Files are writable even though I don't hold locks

**Symptom:** All `.dtsx` files are writable, locking isn't enforced

**Fix:**
```bash
# Verify the config is set
git config --get lfs.setlockablereadonly
# Should return: true

# If not set:
git config lfs.setlockablereadonly true

# Force re-apply permissions
git checkout -- '*.dtsx'

# Verify
ls -la *.dtsx  # Should show r--r--r--
```

### Read-only flag not working on Windows

**Symptom:** Files are writable even with `lfs.setlockablereadonly = true`

**Fix:**
```powershell
# Verify config
git config --get lfs.setlockablereadonly

# Force re-checkout
git checkout -- '*.dtsx'

# Manually verify
Get-ChildItem -Filter "*.dtsx" | Select-Object Name, IsReadOnly
```

If `IsReadOnly` is still `False`, check if your Git version supports the lockable readonly feature (requires Git LFS 2.9+).

---

## Commit & Push Issues

### "COMMIT BLOCKED — Lockable files not locked by you"

**Symptom:** Pre-commit hook prevents your commit

**Fix:**
```bash
# Lock the file first
git lfs lock path/to/file.dtsx

# Retry the commit
git commit -m "your message"
```

### "PUSH BLOCKED — Lockable files not locked by you"

**Symptom:** Pre-push hook prevents your push

**Possible causes:**
1. You released the lock before pushing
2. The pre-commit hook was bypassed with `--no-verify`

**Fix:**
```bash
# Re-lock the file
git lfs lock path/to/file.dtsx

# Push
git push
```

### Push rejected with "Lock verification failed"

**Symptom:** `lfs.locksverify` prevents the push even after locking

**Fix:**
```bash
# Verify you hold the lock
git lfs locks --path="path/to/file.dtsx"

# If the output shows your username, try:
git lfs push --all origin

# If the lock owner doesn't match your Git identity:
git config user.name   # Check your local username
# Must match the username shown by git lfs locks
```

### Pre-commit hook false positive

**Symptom:** Hook blocks you even though you hold the lock

**Possible cause:** Username mismatch between `git config user.name` and the LFS lock owner.

**Fix:**
```bash
# Check what name the lock was acquired under
git lfs locks

# Ensure your local config matches
git config user.name "Your Name Exactly As On GitHub"
```

---

## Network & Authentication Issues

### "Unable to get lock" / network timeout

**Symptom:** Lock command hangs or returns a timeout

**Fix:**
```bash
# Test LFS connectivity
git lfs env

# Check the remote URL
git remote -v

# Test LFS endpoint directly
curl -I https://github.com/<org>/<repo>.git/info/lfs/locks

# If behind a proxy, configure Git:
git config --global http.proxy http://proxy:port
```

### "Authentication required" / 401

**Symptom:** Lock commands fail with authentication errors

**Fix:**
```bash
# Clear cached credentials
git credential reject <<EOF
protocol=https
host=github.com
EOF

# Retry (you'll be prompted to re-authenticate)
git lfs locks

# For GitHub CLI auth:
gh auth login --scopes "repo"
```

### Corporate proxy issues

**Symptom:** LFS operations fail behind corporate firewall

**Fix:**
```bash
# Set proxy for Git
git config --global http.proxy http://proxy.corp.com:8080
git config --global https.proxy http://proxy.corp.com:8080

# For LFS-specific proxy:
git config --global lfs.transfer.enablehrefrewrite true
```

---

## Force-Unlock Procedures

### When to force-unlock

Use `--force` when a team member is:
- Out of office or on leave
- Unreachable (end of day, different timezone)
- No longer on the team
- Holding a stale lock (forgotten/abandoned)

### Steps to force-unlock

```bash
# 1. Identify who holds the lock and for how long
git lfs locks --path="path/to/file.dtsx"

# 2. Try to contact the lock holder first (if possible)

# 3. Force-unlock the file
git lfs unlock path/to/file.dtsx --force

# 4. Lock the file yourself
git lfs lock path/to/file.dtsx

# 5. Continue your work: edit → commit → push → unlock
```

Or with Copilot CLI:
```bash
gh copilot suggest "force unlock path/to/file.dtsx with git lfs"
```

> **Warning:** Force-unlocking can cause data loss if the lock holder has uncommitted changes. Always try to contact the developer first.

### Bulk force-unlock (stale lock cleanup)

```bash
# List all locks to review
git lfs locks

# Force-unlock each stale lock
git lfs unlock path/to/file1.dtsx --force
git lfs unlock path/to/file2.dtsx --force
```

---

## Recovery Procedures

### Recover from accidental force-unlock

If someone force-unlocked your file while you had uncommitted changes:

```bash
# Your changes are still on disk — commit them
git add path/to/file.dtsx
git commit -m "WIP: save changes after force-unlock"

# Re-lock if you need to continue editing
git lfs lock path/to/file.dtsx
```

### Recover from corrupted LFS state

```bash
# Prune stale LFS data
git lfs prune

# Re-fetch all LFS objects
git lfs fetch --all

# Re-checkout to fix permissions
git lfs checkout
```

### Reset all permissions to correct state

```bash
# This forces Git to re-apply all file permissions
# based on lock state + .gitattributes lockable flag
git checkout -- .

# Or specifically for dtsx files:
git checkout -- '*.dtsx'
git checkout -- '*.dtproj'
```

### Complete environment reset

If everything is broken, start fresh:

```bash
git lfs install --local
git config lfs.setlockablereadonly true
git config lfs.locksverify true
git lfs pull
git checkout -- .
```

---

## Diagnostic Commands Cheat Sheet

```bash
# ─── Environment ─────────────────────────────────────────
git --version                        # Git version
git lfs version                      # LFS version
git lfs env                          # Full LFS environment
gh --version                         # GitHub CLI version
gh copilot --version                 # Copilot CLI version

# ─── Configuration ───────────────────────────────────────
git config --get lfs.setlockablereadonly   # Lock enforcement
git config --get lfs.locksverify           # Push verification
git lfs track                              # Tracking rules
cat .gitattributes                         # Raw tracking config

# ─── Lock State ──────────────────────────────────────────
git lfs locks                              # All active locks
git lfs locks --path="<file>"              # Lock on specific file
git lfs locks --limit=100                  # Show more locks

# ─── File State ──────────────────────────────────────────
git lfs status                             # LFS file status
git lfs ls-files                           # All LFS-tracked files
ls -la *.dtsx                              # File permissions (Unix)

# ─── Comprehensive check ─────────────────────────────────
git config --get lfs.setlockablereadonly   # Should say "true"
git config --get lfs.locksverify           # Should say "true"
```

# SSIS LFS Locking — Using Copilot Chat Agent Mode in Visual Studio

> Use natural language in the Copilot Chat Agent Mode panel to lock, unlock, inspect, configure, and troubleshoot Git LFS — without leaving your IDE.

---

## Table of Contents

1. [What Is Copilot Chat Agent Mode?](#what-is-copilot-chat-agent-mode)
2. [Prerequisites](#prerequisites)
3. [Enabling Agent Mode](#enabling-agent-mode)
4. [LFS Locking Commands via Agent Mode](#lfs-locking-commands-via-agent-mode)
5. [Full Daily Workflow in Agent Mode](#full-daily-workflow-in-agent-mode)
6. [Other Useful Git Commands via Agent Mode](#other-useful-git-commands-via-agent-mode)
7. [Advanced Scenarios](#advanced-scenarios)
8. [Tips & Best Practices](#tips--best-practices)

---

## What Is Copilot Chat Agent Mode?

Copilot Chat **Agent Mode** is an agentic capability within Visual Studio (2022 17.9+ with GitHub Copilot extension) and Visual Studio Code. Unlike standard chat, Agent Mode can:

- **Execute terminal commands** on your behalf (with your approval)
- **Chain multi-step operations** autonomously (e.g., pull → lock → stage → commit → push → unlock)
- **Read and edit files** in your workspace
- **Reason about errors** and self-correct when a command fails

This makes it ideal for the Git LFS locking workflow, where multiple commands must be run in a strict sequence.

### Agent Mode vs. Standard Chat vs. Copilot CLI

| Capability | Standard Copilot Chat | Copilot CLI (`gh copilot`) | **Copilot Chat Agent Mode** |
|---|---|---|---|
| Natural language input | ✓ | ✓ | ✓ |
| Runs commands for you | ✗ (shows suggestions) | ✗ (shows commands to copy) | **✓ (executes with approval)** |
| Multi-step automation | ✗ | ✗ | **✓** |
| IDE-integrated | ✓ | ✗ (terminal only) | **✓** |
| File editing | ✓ | ✗ | **✓** |
| Error recovery | ✗ | ✗ | **✓ (retries/adjusts)** |

---

## Prerequisites

| Requirement | How to Verify |
|---|---|
| Visual Studio 2022 v17.9+ **or** VS Code 1.99+ | Help → About |
| GitHub Copilot extension installed & licensed | Extensions → Installed → "GitHub Copilot" & "GitHub Copilot Chat" |
| Copilot Chat Agent Mode enabled | See [Enabling Agent Mode](#enabling-agent-mode) below |
| Git 2.30+ | Terminal: `git --version` |
| Git LFS 3.0+ | Terminal: `git lfs version` |
| Push access to the repository | Terminal: `git push --dry-run` |
| Repository cloned with LFS configured | `.gitattributes` contains `lockable` flag |

---

## Enabling Agent Mode

### In Visual Studio 2022

1. Open **View → GitHub Copilot Chat** (or press `Ctrl+\, Ctrl+C`)
2. In the Copilot Chat panel, click the **mode selector** dropdown (top of the chat panel)
3. Select **"Agent"** mode (instead of "Ask" or "Edit")
4. You'll see the chat label change to indicate Agent Mode is active

### In Visual Studio Code

1. Open the **Chat panel** (click the Copilot icon in the sidebar or press `Ctrl+Shift+I` / `Cmd+Shift+I`)
2. At the top of the chat input, click the **mode selector** dropdown
3. Select **"Agent"** mode
4. The chat input will show the Agent Mode indicator

> **Note:** Agent Mode requires an active GitHub Copilot subscription (Individual, Business, or Enterprise). It is available in Copilot Free with limited usage.

---

## LFS Locking Commands via Agent Mode

Open Copilot Chat in Agent Mode and type these natural language prompts. Copilot will translate them into the correct terminal commands and **ask for your confirmation** before executing.

### Lock a File

```
Lock the file packages/ETL_DailyRefresh.dtsx with Git LFS
```

Copilot will run:
```bash
git lfs lock packages/ETL_DailyRefresh.dtsx
```

### Unlock a File

```
Unlock the file packages/ETL_DailyRefresh.dtsx with Git LFS
```

Copilot will run:
```bash
git lfs unlock packages/ETL_DailyRefresh.dtsx
```

### Force-Unlock Another User's File

```
Force unlock packages/ETL_LoadCustomers.dtsx in Git LFS
```

Copilot will run:
```bash
git lfs unlock packages/ETL_LoadCustomers.dtsx --force
```

### View All Active Locks

```
Show me all active Git LFS locks in this repository
```

Copilot will run:
```bash
git lfs locks
```

### Check Who Locked a Specific File

```
Who has locked packages/ETL_LoadOrders.dtsx?
```

Copilot will run:
```bash
git lfs locks --path="packages/ETL_LoadOrders.dtsx"
```

### Lock Multiple Files at Once

```
Lock all .dtsx files in the packages folder with Git LFS
```

Copilot will run a sequence of lock commands for each file found.

---

## Full Daily Workflow in Agent Mode

You can ask Copilot Agent Mode to execute the entire pull-lock-edit-push-unlock cycle in a single conversation.

### Example: Complete Edit Cycle

**Prompt:**
```
I need to edit packages/ETL_DailyRefresh.dtsx. Pull the latest changes,
lock the file with Git LFS, and let me know when it's ready to edit.
```

**Copilot will execute (with your approval at each step):**
1. `git pull`
2. `git lfs lock packages/ETL_DailyRefresh.dtsx`
3. Confirm the file is now writable

**After editing, prompt:**
```
I'm done editing packages/ETL_DailyRefresh.dtsx. Stage it,
commit with the message "feat: update daily refresh ETL logic",
push to origin, and unlock the file.
```

**Copilot will execute:**
1. `git add packages/ETL_DailyRefresh.dtsx`
2. `git commit -m "feat: update daily refresh ETL logic"`
3. `git push`
4. `git lfs unlock packages/ETL_DailyRefresh.dtsx`

### Example: Multi-File Workflow

**Prompt:**
```
I need to edit ETL_LoadCustomers.dtsx and ETL_LoadOrders.dtsx.
Pull latest, lock both files, and confirm they're ready.
```

**After editing:**
```
Done editing. Commit both files with message
"feat: update customer and order ETL packages", push, then unlock both.
```

---

## Other Useful Git Commands via Agent Mode

Agent Mode is not limited to LFS locking. You can use it for any Git or development operation.

### Git Status & History

| Prompt | What Copilot Runs |
|---|---|
| `Show me the current Git status` | `git status` |
| `Show the last 5 commits` | `git log --oneline -5` |
| `What changed in the last commit?` | `git show --stat HEAD` |
| `Show the diff for packages/ETL_DailyRefresh.dtsx` | `git diff packages/ETL_DailyRefresh.dtsx` |
| `Who last modified ETL_LoadCustomers.dtsx?` | `git log -1 --format="%an %ad" -- packages/ETL_LoadCustomers.dtsx` |

### Branching & Merging

| Prompt | What Copilot Runs |
|---|---|
| `Create a new branch called feature/update-etl` | `git checkout -b feature/update-etl` |
| `Switch to the main branch` | `git checkout main` |
| `List all branches` | `git branch -a` |
| `Delete the branch feature/old-work` | `git branch -d feature/old-work` |
| `Merge feature/update-etl into main` | `git checkout main && git merge feature/update-etl` |
| `Rebase my branch on main` | `git rebase main` |

### Stashing Changes

| Prompt | What Copilot Runs |
|---|---|
| `Stash my current changes` | `git stash` |
| `List all stashes` | `git stash list` |
| `Apply the most recent stash` | `git stash pop` |
| `Stash with a message "WIP: ETL updates"` | `git stash push -m "WIP: ETL updates"` |

### Remote Operations

| Prompt | What Copilot Runs |
|---|---|
| `Push my branch to origin` | `git push -u origin <branch>` |
| `Fetch all remote branches` | `git fetch --all` |
| `Pull with rebase` | `git pull --rebase` |
| `Show all remotes` | `git remote -v` |

### LFS-Specific Diagnostics

| Prompt | What Copilot Runs |
|---|---|
| `Show the Git LFS environment` | `git lfs env` |
| `List all LFS-tracked files` | `git lfs ls-files` |
| `Show LFS tracking rules` | `git lfs track` |
| `Show LFS file status` | `git lfs status` |
| `Check if lfs.setlockablereadonly is enabled` | `git config --get lfs.setlockablereadonly` |
| `Check if lfs.locksverify is enabled` | `git config --get lfs.locksverify` |

### Configuration

| Prompt | What Copilot Runs |
|---|---|
| `Enable LFS read-only enforcement` | `git config lfs.setlockablereadonly true` |
| `Enable LFS lock verification on push` | `git config lfs.locksverify true` |
| `Set my Git username to "John Doe"` | `git config user.name "John Doe"` |
| `Show all Git configuration` | `git config --list` |
| `Track *.dtsx files as lockable in LFS` | `git lfs track "*.dtsx" --lockable` |

### Troubleshooting via Agent Mode

| Prompt | What Copilot Does |
|---|---|
| `My .dtsx files are writable but I don't hold any locks — fix this` | Checks config, sets `lfs.setlockablereadonly true`, runs `git checkout -- '*.dtsx'` |
| `I forgot to lock before editing ETL_DailyRefresh.dtsx. How do I fix this?` | Suggests stash → lock → stash pop → commit workflow |
| `Push is being rejected — help me diagnose` | Runs `git lfs locks`, checks config, identifies missing locks |
| `Reset all LFS file permissions to their correct state` | Runs `git checkout -- '*.dtsx' '*.dtproj'` |
| `Do a full LFS health check on this repository` | Runs `git lfs env`, `git lfs status`, checks config values, verifies tracking rules |

---

## Advanced Scenarios

### Setting Up a New Clone via Agent Mode

**Prompt:**
```
I just cloned this repository. Set up Git LFS with exclusive locking
for all .dtsx and .dtproj files. Enable read-only enforcement and
push verification. Then verify everything is configured correctly.
```

**Copilot will execute the full setup sequence:**
1. `git lfs install`
2. `git lfs track "*.dtsx" --lockable`
3. `git lfs track "*.dtproj" --lockable`
4. `git config lfs.setlockablereadonly true`
5. `git config lfs.locksverify true`
6. `git lfs pull`
7. `git checkout -- '*.dtsx' '*.dtproj'`
8. Verification checks

### Stale Lock Cleanup via Agent Mode

**Prompt:**
```
Show me all active Git LFS locks. I want to review them and force-unlock
any that seem stale (held for more than a few days without recent commits).
```

### Recovering from a Broken LFS State

**Prompt:**
```
My Git LFS setup seems broken — files have wrong permissions
and locks aren't working. Run a full diagnostic and fix any issues you find.
```

**Copilot will:**
1. Check `git lfs env` output
2. Verify `lfs.setlockablereadonly` and `lfs.locksverify` settings
3. Review `.gitattributes` for the `lockable` flag
4. Reset permissions with `git checkout -- '*.dtsx'`
5. Report what it found and fixed

---

## Tips & Best Practices

### 1. Always Review Before Confirming

Agent Mode asks for confirmation before executing each command. **Read the commands carefully** — especially for destructive operations like `--force` unlock or `git reset`.

### 2. Use Specific File Paths

Be explicit about file paths for more accurate results:
```
# Good — specific
Lock packages/ETL_DailyRefresh.dtsx with Git LFS

# Less Specific — Copilot may ask for clarification
Lock the ETL file
```

### 3. Chain Operations in One Prompt

Agent Mode handles multi-step workflows well. Instead of sending one command at a time, describe the full sequence:
```
Pull latest, lock packages/ETL_LoadCustomers.dtsx, then show me
the current Git status
```

### 4. Ask for Explanations

When you're unsure about a command, ask Copilot to explain:
```
Explain what git lfs locks --verify does
```

### 5. Use Agent Mode for Diagnostics

When something isn't working, describe the symptom — Copilot can diagnose and fix:
```
I'm getting "permission denied" when trying to save ETL_DailyRefresh.dtsx in the SSIS designer. Help me fix this.
```

### 6. Confirm Lock Status Before Editing

Make it a habit to verify before opening a file in the SSIS designer:
```
Do I currently hold any Git LFS locks? And is packages/ETL_DailyRefresh.dtsx locked by anyone?
```

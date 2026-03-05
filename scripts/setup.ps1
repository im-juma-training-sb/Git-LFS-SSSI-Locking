# =============================================================================
# SSIS LFS Locking — Unified Setup Script (Windows PowerShell)
# =============================================================================
# Single script for both admin and developer setup.
#
# Usage:
#   .\scripts\setup.ps1              # Developer setup (default)
#   .\scripts\setup.ps1 -Admin       # Admin: configure tracking + commit + push
#   .\scripts\setup.ps1 -Admin -NoPush
# =============================================================================
[CmdletBinding()]
param(
    [switch]$Admin,
    [switch]$NoPush
)

$ErrorActionPreference = "Stop"

function Write-Info    ($msg) { Write-Host "[INFO]  $msg" -ForegroundColor Cyan }
function Write-Success ($msg) { Write-Host "[OK]    $msg" -ForegroundColor Green }
function Write-Warn    ($msg) { Write-Host "[WARN]  $msg" -ForegroundColor Yellow }
function Write-Fail    ($msg) { Write-Host "[FAIL]  $msg" -ForegroundColor Red; exit 1 }

$mode = if ($Admin) { "Admin" } else { "Developer" }

Write-Host ""
Write-Host "============================================="
Write-Host "  SSIS LFS Locking - $mode Setup"
Write-Host "============================================="
Write-Host ""

# ── Prerequisites ────────────────────────────────────────────────────────────
Write-Info "Checking prerequisites..."
try { $null = & git --version; Write-Success "Git: $(git --version)" }
catch { Write-Fail "Git is not installed." }

try { $null = & git lfs version; Write-Success "Git LFS: $(git lfs version)" }
catch { Write-Fail "Git LFS is not installed. https://git-lfs.com" }

try { $repoRoot = & git rev-parse --show-toplevel; Write-Success "Repository: $repoRoot" }
catch { Write-Fail "Not inside a Git repository." }

# Safety check
$homePath = [Environment]::GetFolderPath("UserProfile")
if ($repoRoot -eq $homePath -or $repoRoot -eq "/" -or $repoRoot -eq "C:\") {
    Write-Fail "Repo root is '$repoRoot' - looks like an accidental git init. Fix: rm -rf $repoRoot\.git"
}

Set-Location $repoRoot

# ── Init LFS ─────────────────────────────────────────────────────────────────
Write-Info "Initialising Git LFS..."
& git lfs install --local
Write-Success "Git LFS initialised."

# ── Admin: configure tracking ────────────────────────────────────────────────
if ($Admin) {
    Write-Info "Configuring LFS tracking..."
    & git lfs track "*.dtsx" --lockable 2>$null
    Write-Success "*.dtsx tracked as LFS + lockable."

    $attrs = Get-Content .gitattributes -ErrorAction SilentlyContinue
    if ($attrs -notmatch '\.dtproj') {
        & git lfs track "*.dtproj" --lockable 2>$null
        Write-Success "*.dtproj tracked as LFS + lockable."
    }
}

# ── Configuration ────────────────────────────────────────────────────────────
Write-Info "Applying locking configuration..."
& git config lfs.setlockablereadonly true
Write-Success "lfs.setlockablereadonly = true"
& git config lfs.locksverify true
Write-Success "lfs.locksverify = true"
& git config lfs.concurrenttransfers 8
Write-Success "lfs.concurrenttransfers = 8"

# ── Hooks ─────────────────────────────────────────────────────────────────────
Write-Info "Installing Git hooks..."
$hooksSource = Join-Path $repoRoot "hooks"
$hooksTarget = Join-Path $repoRoot ".git" "hooks"

if (Test-Path $hooksSource) {
    foreach ($h in @("pre-commit", "pre-push")) {
        $src = Join-Path $hooksSource $h
        if (Test-Path $src) {
            Copy-Item $src (Join-Path $hooksTarget $h) -Force
            Write-Success "Installed hook: $h"
        }
    }
} else { Write-Warn "hooks/ directory not found." }

# ── LFS pull & permissions ───────────────────────────────────────────────────
Write-Info "Pulling LFS objects..."
& git lfs pull 2>$null
& git checkout -- '*.dtsx' 2>$null
& git checkout -- '*.dtproj' 2>$null
Write-Success "Files updated."

# ── Admin: commit & push ─────────────────────────────────────────────────────
if ($Admin) {
    & git add .gitattributes
    & git add .lfsconfig 2>$null
    $null = & git diff --cached --quiet 2>$null
    if ($LASTEXITCODE -ne 0) {
        & git commit -m "chore: configure Git LFS locking for SSIS packages (.dtsx)"
        Write-Success "Committed."
        if (-not $NoPush) {
            $branch = & git symbolic-ref --short HEAD 2>$null
            if (-not $branch) { $branch = "main" }
            & git push origin $branch
            Write-Success "Pushed to origin/$branch."
        } else { Write-Warn "Skipped push (-NoPush)." }
    } else { Write-Info "No changes to commit." }
}

# ── Validation ────────────────────────────────────────────────────────────────
Write-Info "Validating..."
& git lfs track

$files = Get-ChildItem -Filter "*.dtsx" -Recurse -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -notlike "*\.git\*" }
if ($files.Count -gt 0) {
    $writable = ($files | Where-Object { -not $_.IsReadOnly }).Count
    if ($writable -gt 0) { Write-Warn "$writable of $($files.Count) .dtsx writable (you may hold locks)." }
    else { Write-Success "All $($files.Count) .dtsx read-only. Locking active." }
} else { Write-Info "No .dtsx files found yet." }

Write-Host ""
Write-Host "============================================="
Write-Host "  $mode Setup Complete!"
Write-Host "============================================="
Write-Host ""
if ($Admin) { Write-Host "  Next: have developers run .\scripts\setup.ps1" }
Write-Host "  Install VS Code extension:"
Write-Host "    code --install-extension TheArche.git-lfs-file-locker"
Write-Host ""

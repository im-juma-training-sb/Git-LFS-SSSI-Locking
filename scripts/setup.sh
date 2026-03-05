#!/usr/bin/env bash
# =============================================================================
# SSIS LFS Locking — Unified Setup Script
# =============================================================================
# Single script for both admin (first-time repo config) and developer
# (per-machine onboarding) setup.
#
# Usage:
#   ./scripts/setup.sh              # Developer setup (default)
#   ./scripts/setup.sh --admin      # Admin: also configures tracking + commits
#   ./scripts/setup.sh --no-push    # Admin: configure but don't push
#
# What it does:
#   Always:  verify prereqs, init LFS, set config, install hooks, validate
#   --admin: also run git lfs track, commit .gitattributes, push
# =============================================================================
set -euo pipefail
IFS=$'\n\t'

# ── Colours & helpers ────────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'
info()    { echo -e "${BLUE}[INFO]${NC}  $*"; }
success() { echo -e "${GREEN}[OK]${NC}    $*"; }
warn()    { echo -e "${YELLOW}[WARN]${NC}  $*"; }
fail()    { echo -e "${RED}[FAIL]${NC}  $*"; exit 1; }

# ── Parse flags ──────────────────────────────────────────────────────────────
ADMIN=false
SKIP_PUSH=false
for arg in "$@"; do
    case "$arg" in
        --admin)   ADMIN=true ;;
        --no-push) SKIP_PUSH=true ;;
        -h|--help)
            echo "Usage: ./scripts/setup.sh [--admin] [--no-push]"
            echo "  --admin    First-time repo configuration (tracking + commit + push)"
            echo "  --no-push  With --admin: skip the final git push"
            exit 0 ;;
        *) warn "Unknown flag: $arg" ;;
    esac
done

MODE="Developer"
[[ "$ADMIN" == "true" ]] && MODE="Admin"

echo ""
echo "============================================="
echo "  SSIS LFS Locking — ${MODE} Setup"
echo "============================================="
echo ""

# ── Step 1: Prerequisites ────────────────────────────────────────────────────
info "Checking prerequisites..."

command -v git &>/dev/null || fail "Git is not installed. Install Git 2.30+ and retry."
GIT_VERSION=$(git --version | awk '{print $3}')
success "Git: v${GIT_VERSION}"

command -v git-lfs &>/dev/null || fail "Git LFS is not installed.\n  macOS:  brew install git-lfs\n  Linux:  sudo apt install git-lfs\n  Windows: https://git-lfs.com"
LFS_VERSION=$(git lfs version | awk '{print $1}' | sed 's/git-lfs\///')
success "Git LFS: v${LFS_VERSION}"

git rev-parse --is-inside-work-tree &>/dev/null || fail "Not inside a Git repository. cd into the repo and retry."
REPO_ROOT=$(git rev-parse --show-toplevel)

# Safety: refuse to run if the repo root is a home/system directory
case "${REPO_ROOT}" in
    "$HOME"|"/"|"/tmp"|"/Users"|"/home")
        fail "Repo root is '${REPO_ROOT}' — looks like an accidental git init.\n  Fix: rm -rf ${REPO_ROOT}/.git\n  Then clone your project properly and re-run this script." ;;
esac

cd "${REPO_ROOT}"
success "Repository: ${REPO_ROOT}"

# ── Step 2: Initialise Git LFS ──────────────────────────────────────────────
info "Initialising Git LFS..."
git lfs install --local
success "Git LFS initialised (local scope)."

# ── Step 3: Admin-only — configure tracking ─────────────────────────────────
if [[ "$ADMIN" == "true" ]]; then
    info "Configuring LFS tracking with lockable flag..."
    git lfs track "*.dtsx" --lockable 2>/dev/null || true
    success "*.dtsx tracked as LFS + lockable."

    if ! grep -q '\.dtproj' .gitattributes 2>/dev/null; then
        git lfs track "*.dtproj" --lockable 2>/dev/null || true
        success "*.dtproj tracked as LFS + lockable."
    else
        info "*.dtproj already tracked."
    fi
fi

# ── Step 4: Local configuration ─────────────────────────────────────────────
info "Applying locking configuration..."
git config lfs.setlockablereadonly true
success "lfs.setlockablereadonly = true"

git config lfs.locksverify true
success "lfs.locksverify = true"

git config lfs.concurrenttransfers 8
success "lfs.concurrenttransfers = 8"

# ── Step 5: Install Git hooks ────────────────────────────────────────────────
info "Installing Git hooks..."
HOOKS_DIR="${REPO_ROOT}/hooks"
GIT_HOOKS_DIR="${REPO_ROOT}/.git/hooks"

HOOKS_INSTALLED=0
if [[ -d "${HOOKS_DIR}" ]]; then
    for hook_file in "${HOOKS_DIR}"/pre-commit "${HOOKS_DIR}"/pre-push; do
        if [[ -f "$hook_file" ]]; then
            HOOK_NAME=$(basename "$hook_file")
            cp "$hook_file" "${GIT_HOOKS_DIR}/${HOOK_NAME}"
            chmod +x "${GIT_HOOKS_DIR}/${HOOK_NAME}"
            success "Installed hook: ${HOOK_NAME}"
            ((HOOKS_INSTALLED++))
        fi
    done
fi
[[ "$HOOKS_INSTALLED" -eq 0 ]] && warn "No hooks found in hooks/ — skipping."

# ── Step 6: Pull LFS objects & fix permissions ───────────────────────────────
info "Pulling LFS objects..."
git lfs pull 2>/dev/null || warn "LFS pull had warnings (may be normal on first setup)."

info "Resetting file permissions for lockable files..."
git checkout -- '*.dtsx' 2>/dev/null || true
git checkout -- '*.dtproj' 2>/dev/null || true
success "File permissions updated."

# ── Step 7: Admin-only — commit & push ──────────────────────────────────────
if [[ "$ADMIN" == "true" ]]; then
    info "Staging configuration files..."
    git add .gitattributes
    git add .lfsconfig 2>/dev/null || true

    if git diff --cached --quiet; then
        info "No changes to commit (configuration already up to date)."
    else
        git commit -m "chore: configure Git LFS locking for SSIS packages (.dtsx)

- Track *.dtsx and *.dtproj as LFS objects with lockable flag
- Enable lfs.setlockablereadonly for filesystem enforcement
- Enable lfs.locksverify for push-time lock verification"
        success "Configuration committed."

        if [[ "$SKIP_PUSH" == "true" ]]; then
            warn "Skipping push (--no-push). Remember to push manually."
        else
            DEFAULT_BRANCH=$(git symbolic-ref --short HEAD 2>/dev/null || echo "main")
            info "Pushing to origin/${DEFAULT_BRANCH}..."
            git push origin "${DEFAULT_BRANCH}"
            success "Pushed to origin/${DEFAULT_BRANCH}."
        fi
    fi
fi

# ── Step 8: Validation ──────────────────────────────────────────────────────
info "Validating setup..."
echo ""
echo "  Tracking rules:"
git lfs track 2>/dev/null | head -10
echo ""

DTSX_COUNT=$(find . -name "*.dtsx" -not -path "./.git/*" 2>/dev/null | wc -l | tr -d ' ')
if [[ "${DTSX_COUNT}" -gt 0 ]]; then
    WRITABLE=$(find . -name "*.dtsx" -not -path "./.git/*" -writable 2>/dev/null | wc -l | tr -d ' ')
    if [[ "$WRITABLE" -gt 0 ]]; then
        warn "${WRITABLE} of ${DTSX_COUNT} .dtsx file(s) are writable (you may hold locks)."
    else
        success "All ${DTSX_COUNT} .dtsx file(s) are read-only. Locking active."
    fi
else
    info "No .dtsx files found yet (OK for a fresh project)."
fi

# ── Done ─────────────────────────────────────────────────────────────────────
echo ""
echo "============================================="
echo "  ${MODE} Setup Complete!"
echo "============================================="
echo ""
if [[ "$ADMIN" == "true" ]]; then
    echo "  Next: have every developer run ./scripts/setup.sh"
fi
echo "  Install the VS Code extension:"
echo "    code --install-extension TheArche.git-lfs-file-locker"
echo ""
echo "  Daily workflow:"
echo "    1. git pull"
echo "    2. Right-click .dtsx → Git LFS: Lock File"
echo "    3. Edit the package"
echo "    4. Commit & Push"
echo "    5. Right-click .dtsx → Git LFS: Unlock File"
echo ""

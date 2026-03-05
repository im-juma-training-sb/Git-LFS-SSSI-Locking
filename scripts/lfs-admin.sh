#!/usr/bin/env bash
# =============================================================================
# SSIS LFS Locking — Admin & Management Tool
# =============================================================================
# Single tool with subcommands for all lock management tasks.
#
# Usage:
#   ./scripts/lfs-admin.sh <command> [options]
#
# Commands:
#   check                  Validate local environment setup
#   locks [--user X]       List active locks (optionally filtered)
#   status [--output F]    Full lock audit report
#   unlock <path>          Force-unlock a specific file
#   unlock --user <name>   Force-unlock all files by a user
#   unlock --all           Force-unlock everything (nuclear)
#   cleanup [--dry-run]    Find and release stale locks (7+ days)
#   help                   Show this help
# =============================================================================
set -euo pipefail

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'
info()    { echo -e "${BLUE}[INFO]${NC}  $*"; }
success() { echo -e "${GREEN}[OK]${NC}    $*"; }
warn()    { echo -e "${YELLOW}[WARN]${NC}  $*"; }
fail()    { echo -e "${RED}[FAIL]${NC}  $*"; exit 1; }

COMMAND="${1:-help}"
shift 2>/dev/null || true

# ═════════════════════════════════════════════════════════════════════════════
# HELP
# ═════════════════════════════════════════════════════════════════════════════
cmd_help() {
    echo ""
    echo "Usage: ./scripts/lfs-admin.sh <command> [options]"
    echo ""
    echo "Commands:"
    echo "  check                  Validate local environment"
    echo "  locks [--user X]       List active locks"
    echo "  status [--output F]    Full lock audit report"
    echo "  unlock <path>          Force-unlock a file"
    echo "  unlock --user <name>   Force-unlock all by user"
    echo "  unlock --all           Force-unlock everything"
    echo "  cleanup [--dry-run]    Find stale locks (7+ days)"
    echo "  help                   Show this help"
    echo ""
}

# ═════════════════════════════════════════════════════════════════════════════
# CHECK — environment validation
# ═════════════════════════════════════════════════════════════════════════════
cmd_check() {
    PASS=0; FAIL_COUNT=0; WARN_COUNT=0
    check_pass() { ((PASS++)); echo -e "  ${GREEN}✓${NC} $*"; }
    check_fail() { ((FAIL_COUNT++)); echo -e "  ${RED}✗${NC} $*"; }
    check_warn() { ((WARN_COUNT++)); echo -e "  ${YELLOW}!${NC} $*"; }

    echo ""
    echo "═══════════════════════════════════════════════"
    echo "  Environment Check"
    echo "═══════════════════════════════════════════════"
    echo ""

    # Git
    if command -v git &>/dev/null; then
        GIT_VER=$(git --version | awk '{print $3}')
        check_pass "Git v${GIT_VER}"
    else check_fail "Git not installed"; fi

    # Git LFS
    if command -v git-lfs &>/dev/null; then
        check_pass "Git LFS $(git lfs version | awk '{print $1}' | sed 's/git-lfs\///')"
    else check_fail "Git LFS not installed"; fi

    # Repo
    if git rev-parse --is-inside-work-tree &>/dev/null; then
        check_pass "Inside repo: $(git rev-parse --show-toplevel)"
    else check_fail "Not inside a Git repo"; echo ""; return 1; fi

    # .gitattributes
    if [[ -f .gitattributes ]] && grep -q '\.dtsx.*lockable' .gitattributes; then
        check_pass "*.dtsx marked lockable"
    else check_fail "*.dtsx NOT lockable in .gitattributes"; fi

    # Config
    local RO=$(git config --get lfs.setlockablereadonly 2>/dev/null || echo "not set")
    [[ "$RO" == "true" ]] && check_pass "lfs.setlockablereadonly = true" || check_fail "lfs.setlockablereadonly = ${RO}"

    local LV=$(git config --get lfs.locksverify 2>/dev/null || echo "not set")
    [[ "$LV" == "true" ]] && check_pass "lfs.locksverify = true" || check_warn "lfs.locksverify = ${LV}"

    # Hooks
    [[ -x .git/hooks/pre-commit ]] && check_pass "pre-commit hook" || check_warn "pre-commit hook missing"
    [[ -x .git/hooks/pre-push ]]   && check_pass "pre-push hook"   || check_warn "pre-push hook missing"

    # File permissions
    local COUNT=$(find . -name "*.dtsx" -not -path "./.git/*" 2>/dev/null | wc -l | tr -d ' ')
    if [[ "$COUNT" -gt 0 ]]; then
        local WR=$(find . -name "*.dtsx" -not -path "./.git/*" -writable 2>/dev/null | wc -l | tr -d ' ')
        [[ "$WR" -eq 0 ]] && check_pass "All ${COUNT} .dtsx read-only" || check_warn "${WR}/${COUNT} .dtsx writable"
    else check_warn "No .dtsx files found"; fi

    echo ""
    echo -e "  Results: ${GREEN}${PASS} passed${NC}, ${RED}${FAIL_COUNT} failed${NC}, ${YELLOW}${WARN_COUNT} warnings${NC}"
    echo ""
    [[ "$FAIL_COUNT" -gt 0 ]] && echo "  Run ./scripts/setup.sh to fix." && return 1
    return 0
}

# ═════════════════════════════════════════════════════════════════════════════
# LOCKS — list active locks
# ═════════════════════════════════════════════════════════════════════════════
cmd_locks() {
    local USER_FILTER="" PATTERN_FILTER=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --user)   USER_FILTER="$2"; shift 2 ;;
            --filter) PATTERN_FILTER="$2"; shift 2 ;;
            *) shift ;;
        esac
    done

    echo ""
    echo -e "${BLUE}═══ Active Locks ═══${NC}"
    echo ""

    LOCKS=$(git lfs locks 2>/dev/null || echo "")
    [[ -n "$USER_FILTER" ]]    && LOCKS=$(echo "$LOCKS" | grep -i "$USER_FILTER" || true)
    [[ -n "$PATTERN_FILTER" ]] && LOCKS=$(echo "$LOCKS" | grep -i "$PATTERN_FILTER" || true)

    if [[ -z "$LOCKS" ]]; then
        echo -e "  ${GREEN}No active locks.${NC}"
    else
        local C=$(echo "$LOCKS" | wc -l | tr -d ' ')
        echo -e "  ${YELLOW}${C} lock(s):${NC}"
        echo ""
        printf "  %-50s %-20s %s\n" "FILE" "OWNER" "ID"
        printf "  %-50s %-20s %s\n" "──────────────────────────────────────────────────" "──────────────────" "────────"
        echo "$LOCKS" | while read -r fp owner id; do printf "  %-50s %-20s %s\n" "$fp" "$owner" "$id"; done
    fi
    echo ""
}

# ═════════════════════════════════════════════════════════════════════════════
# STATUS — full audit report
# ═════════════════════════════════════════════════════════════════════════════
cmd_status() {
    local OUTPUT_FILE=""
    while [[ $# -gt 0 ]]; do
        case "$1" in --output) OUTPUT_FILE="$2"; shift 2 ;; *) shift ;; esac
    done

    _report() {
        echo ""
        echo "============================================="
        echo "  Lock Status Report — $(date '+%Y-%m-%d %H:%M:%S %Z')"
        echo "  Repo:   $(git remote get-url origin 2>/dev/null || echo 'local')"
        echo "  Branch: $(git branch --show-current 2>/dev/null || echo 'detached')"
        echo "============================================="
        echo ""

        echo "── Active Locks ────────────────────────────────"
        LOCKS=$(git lfs locks 2>/dev/null || echo "")
        if [[ -z "$LOCKS" ]]; then echo "  None.";
        else echo "$LOCKS" | while read -r f o i; do printf "  %-50s %-20s %s\n" "$f" "$o" "$i"; done; fi
        echo ""

        echo "── Lockable Files ──────────────────────────────"
        ALL=$(find . \( -name "*.dtsx" -o -name "*.dtproj" \) -not -path "./.git/*" 2>/dev/null | sort)
        if [[ -z "$ALL" ]]; then echo "  None found.";
        else
            echo "$ALL" | while read -r file; do
                PERM=$([[ -w "$file" ]] && echo "writable" || echo "read-only")
                LINFO=$(echo "$LOCKS" | grep -F "$file" || true)
                LSTATUS=$([[ -n "$LINFO" ]] && echo "LOCKED by $(echo "$LINFO" | awk '{print $2}')" || echo "unlocked")
                printf "  %-50s %-12s %s\n" "$file" "$PERM" "$LSTATUS"
            done
        fi
        echo ""

        echo "── Config ─────────────────────────────────────"
        echo "  lfs.setlockablereadonly = $(git config --get lfs.setlockablereadonly 2>/dev/null || echo 'not set')"
        echo "  lfs.locksverify         = $(git config --get lfs.locksverify 2>/dev/null || echo 'not set')"
        echo ""
    }

    if [[ -n "$OUTPUT_FILE" ]]; then
        _report > "$OUTPUT_FILE"
        success "Report saved to ${OUTPUT_FILE}"
    else
        _report
    fi
}

# ═════════════════════════════════════════════════════════════════════════════
# UNLOCK — force-unlock files
# ═════════════════════════════════════════════════════════════════════════════
cmd_unlock() {
    local MODE="" TARGET=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --user) MODE="user"; TARGET="$2"; shift 2 ;;
            --all)  MODE="all"; shift ;;
            *)      MODE="file"; TARGET="$1"; shift ;;
        esac
    done

    [[ -z "$MODE" ]] && fail "Usage: lfs-admin.sh unlock <path> | --user <name> | --all"

    echo ""
    info "Current locks:"
    git lfs locks 2>/dev/null || true
    echo ""
    warn "Force-unlocking can cause data loss if the owner has uncommitted changes."
    read -rp "Continue? (yes/no): " confirm
    [[ "$confirm" != "yes" ]] && { info "Aborted."; return; }

    case "$MODE" in
        file)
            git lfs unlock "${TARGET}" --force
            success "Unlocked: ${TARGET}" ;;
        user)
            git lfs locks | grep "${TARGET}" | awk '{print $1}' | while read -r fp; do
                git lfs unlock "$fp" --force; success "Unlocked: $fp"
            done ;;
        all)
            git lfs locks | awk '{print $1}' | while read -r fp; do
                [[ -n "$fp" ]] && git lfs unlock "$fp" --force && success "Unlocked: $fp"
            done ;;
    esac
    echo ""
}

# ═════════════════════════════════════════════════════════════════════════════
# CLEANUP — find stale locks
# ═════════════════════════════════════════════════════════════════════════════
cmd_cleanup() {
    local DRY_RUN=false
    [[ "${1:-}" == "--dry-run" ]] && DRY_RUN=true

    echo ""
    echo -e "${BLUE}═══ Stale Lock Cleanup ═══${NC}"
    echo ""

    LOCKS=$(git lfs locks 2>/dev/null || echo "")
    if [[ -z "$LOCKS" ]]; then
        success "No active locks."
        return
    fi

    echo "$LOCKS" | while read -r filepath owner lockid; do
        [[ -z "$filepath" ]] && continue
        RECENT=$(git log --since="7 days ago" --author="$owner" --oneline -- "$filepath" 2>/dev/null | head -1)

        if [[ -z "$RECENT" ]]; then
            echo -e "  ${YELLOW}STALE${NC}  $filepath  (owner: $owner, no commits in 7 days)"
            if [[ "$DRY_RUN" == "false" ]]; then
                read -rp "  Force unlock? (yes/no): " ans
                [[ "$ans" == "yes" ]] && git lfs unlock "$filepath" --force && success "  Unlocked."
            fi
        else
            echo -e "  ${GREEN}ACTIVE${NC} $filepath  (owner: $owner)"
        fi
    done

    echo ""
    [[ "$DRY_RUN" == "true" ]] && warn "Dry run — no changes made."
    echo ""
}

# ═════════════════════════════════════════════════════════════════════════════
# DISPATCH
# ═════════════════════════════════════════════════════════════════════════════
case "$COMMAND" in
    check)   cmd_check "$@" ;;
    locks)   cmd_locks "$@" ;;
    status)  cmd_status "$@" ;;
    unlock)  cmd_unlock "$@" ;;
    cleanup) cmd_cleanup "$@" ;;
    help|-h|--help) cmd_help ;;
    *)       echo "Unknown command: $COMMAND"; cmd_help; exit 1 ;;
esac

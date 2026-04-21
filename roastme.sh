#!/bin/bash

# Follow symlinks so `ln -s .../roastme.sh ~/.local/bin/roastme` works: we need
# $__DIR to point at the real script location (for lib/, fetch.sh, analyze.sh),
# not at ~/.local/bin. Portable across Linux and BSD (no `readlink -f`).
__SRC="${BASH_SOURCE[0]}"
while [ -L "$__SRC" ]; do
    __DIR="$(cd "$(dirname "$__SRC")" && pwd)"
    __SRC="$(readlink "$__SRC")"
    [[ "$__SRC" != /* ]] && __SRC="$__DIR/$__SRC"
done
__DIR="$(cd "$(dirname "$__SRC")" && pwd)"

# shellcheck source=lib/print.sh
source "$__DIR/lib/print.sh"

###
###  roastme - pull human review comments on your recent PRs in the repo
###            you're standing in, and let Cursor's headless `agent` CLI
###            distill them into a personal lessons file.
###
###   Usage:
###       $ roastme                 # fetch + analyze (default 30d)
###       $ roastme --fetch-only    # only fetch, skip analysis
###       $ roastme --analyze-only  # only analyze the existing file
###       $ roastme --days 60       # override the lookback window
###
###   Output files live next to this script, under out/:
###       <roastme>/out/comments.md
###       <roastme>/out/lessons.md
###

main () {
    local DAYS=30
    local FETCH_ONLY=0
    local ANALYZE_ONLY=0

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --fetch-only)
                FETCH_ONLY=1
                shift
                ;;
            --analyze-only)
                ANALYZE_ONLY=1
                shift
                ;;
            --days)
                DAYS="$2"
                shift 2
                ;;
            --days=*)
                DAYS="${1#*=}"
                shift
                ;;
            -h|--help)
                grep '^###' "$0" | sed 's/^###//'
                exit 0
                ;;
            *)
                fail "Unknown argument: $1"
                ;;
        esac
    done

    if [[ $ANALYZE_ONLY -ne 1 ]]; then
        "$__DIR/fetch.sh" --days "$DAYS" || exit 1
    fi

    if [[ $FETCH_ONLY -eq 1 ]]; then
        exit 0
    fi

    "$__DIR/analyze.sh" || exit 1
}

main "$@"

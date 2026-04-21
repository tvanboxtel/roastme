#!/bin/bash

set -euo pipefail

__SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/print.sh
source "$__SCRIPT_DIR/lib/print.sh"

###
###  analyze.sh - hand the fetched comments to Cursor's headless `agent`
###              CLI and let it write out/lessons.md.
###
###   Usage:
###       $ roastme --analyze-only
###

COMMENTS_FILE="$__SCRIPT_DIR/out/comments.md"
PROMPT_FILE="$__SCRIPT_DIR/prompts/analyze.md"
LESSONS_FILE="$__SCRIPT_DIR/out/lessons.md"

if [[ ! -f "$COMMENTS_FILE" ]]; then
    fail "No comments file at ${COMMENTS_FILE}. Run 'roastme --fetch-only' first."
fi

if [[ ! -f "$PROMPT_FILE" ]]; then
    fail "Missing prompt file at ${PROMPT_FILE}."
fi

ensure_agent_installed () {
    if command -v agent >/dev/null 2>&1; then
        return 0
    fi

    # Installer drops the binary in ~/.local/bin; it may not be on PATH yet
    # in the current shell, so check that location directly before giving up.
    if [[ -x "$HOME/.local/bin/agent" ]]; then
        export PATH="$HOME/.local/bin:$PATH"
        return 0
    fi

    printYellow "Cursor 'agent' CLI not found on PATH."
    echo
    echo "roastme needs it to analyze the fetched comments."
    echo "Install command: curl https://cursor.com/install -fsS | bash"
    echo

    if [[ "${CI:-}" ]] || [[ ! -t 0 ]]; then
        fail "Non-interactive session; skipping auto-install. Install manually and re-run."
    fi

    echo -e "Install it now? (Y/n)"
    local yn
    while true; do
        read -rp "> " yn
        case "${yn:-y}" in
            [Yy]*) break ;;
            [Nn]*) fail "Aborted. Install manually with the command above and re-run." ;;
            *) echo "Please answer yes or no" ;;
        esac
    done

    printGreen "Installing Cursor agent CLI..."
    curl https://cursor.com/install -fsS | bash || fail "Installer exited with a non-zero status."

    # Pick up the freshly installed binary for the rest of this process.
    if [[ -x "$HOME/.local/bin/agent" ]]; then
        export PATH="$HOME/.local/bin:$PATH"
    fi

    if ! command -v agent >/dev/null 2>&1; then
        fail "Install completed but 'agent' is still not on PATH. Open a new shell or add \$HOME/.local/bin to your PATH."
    fi

    printGreen "Installed. Make sure \$HOME/.local/bin is on your PATH in future sessions (see README.md)."
}

ensure_agent_installed

printGreen "Running agent on ${COMMENTS_FILE}..."
echo

# The prompt template uses {{COMMENTS_FILE}} / {{LESSONS_FILE}} placeholders so
# it stays repo-agnostic; we inject absolute paths at run time. Using a `|`
# sed delimiter avoids issues when paths contain `/`.
PROMPT=$(sed \
    -e "s|{{COMMENTS_FILE}}|${COMMENTS_FILE}|g" \
    -e "s|{{LESSONS_FILE}}|${LESSONS_FILE}|g" \
    "$PROMPT_FILE")

# `-p` runs headless (print mode); `--force` lets it write files without prompting.
agent -p --force --output-format text "$PROMPT"

echo
if [[ -f "$LESSONS_FILE" ]]; then
    printGreen "Lessons written to ${LESSONS_FILE}"
else
    printWarning "Agent finished but ${LESSONS_FILE} was not created. Check the output above."
    exit 1
fi

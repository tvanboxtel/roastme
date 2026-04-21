#!/bin/bash

set -euo pipefail

__SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/print.sh
source "$__SCRIPT_DIR/lib/print.sh"

###
###  fetch.sh - pull all human-authored review/conversation comments on your
###             recent PRs via `gh` and write them to out/comments.md.
###
###   Usage:
###       $ roastme --fetch-only [--days 30]
###

DAYS=30

while [[ $# -gt 0 ]]; do
    case "$1" in
        --days) DAYS="$2"; shift 2 ;;
        --days=*) DAYS="${1#*=}"; shift ;;
        -h|--help)
            grep '^###' "$0" | sed 's/^###//'
            exit 0
            ;;
        *) fail "Unknown argument: $1" ;;
    esac
done

if ! command -v gh >/dev/null 2>&1; then
    fail "gh CLI is required. Install it from https://cli.github.com/ and run 'gh auth login'."
fi
if ! command -v jq >/dev/null 2>&1; then
    fail "jq is required. Install it with your package manager."
fi
if ! gh auth status >/dev/null 2>&1; then
    fail "gh is not authenticated. Run 'gh auth login' first."
fi

# Repo and user are auto-detected. `gh repo view` reads the origin remote of
# the current directory's git repo, so cd into the repo you want roasted
# before running this. You can override the repo with GH_REPO=owner/name.
if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1 && [[ -z "${GH_REPO:-}" ]]; then
    fail "Not inside a git repo. cd into a checkout of the repo whose PRs you want to roast, or set GH_REPO=owner/name."
fi

# Bots whose comments we never want to learn from.
# Extend as needed; matching is exact on user.login.
BOTS=(
    cursor
    cursoragent
    graphite-app
    codecov
    github-actions
    dependabot
    sentry-io
    sonarcloud
    renovate
    coderabbitai
)
BOTS_JSON=$(printf '%s\n' "${BOTS[@]}" | jq -R . | jq -s .)

REPO=$(gh repo view --json nameWithOwner -q .nameWithOwner)
ME=$(gh api user -q .login)

# macOS `date` and GNU `date` differ; support both.
if date -u -d "1 day ago" >/dev/null 2>&1; then
    SINCE=$(date -u -d "${DAYS} days ago" "+%Y-%m-%dT%H:%M:%SZ")
    SINCE_DATE=$(date -u -d "${DAYS} days ago" "+%Y-%m-%d")
else
    SINCE=$(date -u -v-"${DAYS}"d "+%Y-%m-%dT%H:%M:%SZ")
    SINCE_DATE=$(date -u -v-"${DAYS}"d "+%Y-%m-%d")
fi

OUT_DIR="$__SCRIPT_DIR/out"
OUT_FILE="$OUT_DIR/comments.md"
mkdir -p "$OUT_DIR"

printGreen "Fetching PRs authored by @${ME} in ${REPO} updated since ${SINCE_DATE}..."

PRS_JSON=$(gh pr list \
    --author "@me" \
    --state all \
    --search "updated:>${SINCE_DATE}" \
    --json number,title,url,state,updatedAt \
    --limit 200)

PR_COUNT=$(echo "$PRS_JSON" | jq 'length')
printGreen "Found ${PR_COUNT} PR(s)."

if [[ "$PR_COUNT" == "0" ]]; then
    {
        echo "# Roastme: no PRs for @${ME} in ${REPO} in the last ${DAYS} days"
        echo
        echo "_Window: since ${SINCE_DATE}_"
    } > "$OUT_FILE"
    printYellow "Nothing to fetch. Wrote empty report to ${OUT_FILE}."
    exit 0
fi

TMP=$(mktemp)
trap 'rm -f "$TMP" "${TMP}.sorted"' EXIT

# jq filter applied to every array response; drops bots, self, empty, stale.
# Inputs: $me, $since, $bots
FILTER='
  map(select(
    .user != null
    and (.user.type // "") != "Bot"
    and ((.user.login | endswith("[bot]")) | not)
    and (.user.login != $me)
    and (([.user.login] | inside($bots)) | not)
    and (.body != null)
    and ((.body | gsub("\\s"; "")) != "")
    and (.created_at >= $since)
  ))
'

echo "$PRS_JSON" | jq -c 'sort_by(.number) | reverse | .[]' | while read -r PR; do
    NUM=$(echo "$PR" | jq -r .number)
    TITLE=$(echo "$PR" | jq -r .title)
    URL=$(echo "$PR" | jq -r .url)
    STATE=$(echo "$PR" | jq -r .state)

    printGray "  PR #${NUM} [${STATE}] ${TITLE}"

    gh api --paginate "repos/${REPO}/pulls/${NUM}/comments" \
        | jq -c --arg me "$ME" --arg since "$SINCE" --argjson bots "$BOTS_JSON" \
               --arg num "$NUM" --arg title "$TITLE" --arg url "$URL" \
               "$FILTER | .[] | {
                    kind: \"inline\",
                    pr_num: \$num, pr_title: \$title, pr_url: \$url,
                    author: .user.login,
                    created_at: .created_at,
                    html_url: .html_url,
                    path: .path,
                    line: (.line // .original_line),
                    diff_hunk: .diff_hunk,
                    body: .body
                }" \
        >> "$TMP"

    gh api --paginate "repos/${REPO}/pulls/${NUM}/reviews" \
        | jq -c --arg me "$ME" --arg since "$SINCE" --argjson bots "$BOTS_JSON" \
               --arg num "$NUM" --arg title "$TITLE" --arg url "$URL" \
               "$FILTER | .[] | {
                    kind: (\"review:\" + ((.state // \"commented\") | ascii_downcase)),
                    pr_num: \$num, pr_title: \$title, pr_url: \$url,
                    author: .user.login,
                    created_at: (.submitted_at // .created_at),
                    html_url: .html_url,
                    body: .body
                }" \
        >> "$TMP"

    gh api --paginate "repos/${REPO}/issues/${NUM}/comments" \
        | jq -c --arg me "$ME" --arg since "$SINCE" --argjson bots "$BOTS_JSON" \
               --arg num "$NUM" --arg title "$TITLE" --arg url "$URL" \
               "$FILTER | .[] | {
                    kind: \"conversation\",
                    pr_num: \$num, pr_title: \$title, pr_url: \$url,
                    author: .user.login,
                    created_at: .created_at,
                    html_url: .html_url,
                    body: .body
                }" \
        >> "$TMP"
done

jq -s 'sort_by(-(.pr_num | tonumber), .created_at)' "$TMP" > "${TMP}.sorted"
TOTAL=$(jq 'length' "${TMP}.sorted")

{
    echo "# Roastme: human review comments on @${ME}'s PRs"
    echo
    echo "- Repo: \`${REPO}\`"
    echo "- Window: last ${DAYS} days (since ${SINCE_DATE})"
    echo "- PRs considered: ${PR_COUNT}"
    echo "- Comments collected: ${TOTAL}"
    echo

    if [[ "$TOTAL" == "0" ]]; then
        echo "_No human review/conversation comments matched the filters._"
    else
        jq -r '
          group_by(.pr_num)
          | sort_by(-(.[0].pr_num | tonumber))
          | .[]
          | "\n---\n\n## PR #\(.[0].pr_num) — \(.[0].pr_title)\n\n<\(.[0].pr_url)>\n\n"
            + (
                map(
                    if .kind == "inline" then
                        "### inline — @\(.author) on `\(.path // "?"):\(.line // "?")` — \(.created_at)\n\n```diff\n\(.diff_hunk // "")\n```\n\n\(.body)\n"
                    elif (.kind | startswith("review:")) then
                        "### \(.kind) — @\(.author) — \(.created_at)\n\n\(.body)\n"
                    else
                        "### conversation — @\(.author) — \(.created_at)\n\n\(.body)\n"
                    end
                ) | join("\n")
              )
        ' "${TMP}.sorted"
    fi
} > "$OUT_FILE"

printGreen "Wrote ${TOTAL} comment(s) across ${PR_COUNT} PR(s) to ${OUT_FILE}"

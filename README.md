# roastme

Pull human review comments on my recent PRs and let Cursor distill them into
a personal lessons file I can paste into my Cursor User Rules.

Standalone tool; not repo-specific. `cd` into any checkout of a GitHub repo
you author PRs in, run `roastme`, and the script figures out who you are
(from `gh api user`) and which repo to target (from the git remote).

## TL;DR

One-time install:

```bash
git clone git@github.com:tvanboxtel/roastme.git ~/Documents/roastme
chmod +x ~/Documents/roastme/roastme.sh
ln -s ~/Documents/roastme/roastme.sh ~/.local/bin/roastme

# prereqs
gh auth login                                  # 'repo' scope
curl https://cursor.com/install -fsS | bash    # Cursor `agent` CLI
agent login
# (confirm `~/.local/bin` is on your PATH and `jq` is installed)
```

Then, from any repo you author PRs in:

```bash
cd ~/some/repo
roastme
```

Results land in `~/Documents/roastme/out/lessons.md` — paste into your Cursor
User Rules.

## How it works

1. `fetch.sh` uses `gh` to list PRs I authored in the last N days (default 30),
   then pulls three comment streams per PR:
   - inline review comments (with file, line, and diff hunk)
   - review summaries (`APPROVED` / `CHANGES_REQUESTED` / `COMMENTED`)
   - top-level PR conversation comments

   It filters out bots, my own comments, empty bodies, and anything older than
   the cutoff, then writes everything to `out/comments.md` grouped by PR.

2. `analyze.sh` runs Cursor's headless `agent` CLI with the prompt in
   `prompts/analyze.md`. The agent reads `out/comments.md`, clusters the
   feedback into themes, merges with any existing `out/lessons.md`, and
   overwrites `out/lessons.md` with short actionable rules. It also prints
   the top 5 recurring themes to stdout.

Everything under `out/` is gitignored.

## Prereqs

- `gh` authenticated with `repo` scope: `gh auth login`
- `jq`
- Cursor CLI (`agent`) for the analyze step. `analyze.sh` will offer to
  install it for you (`curl https://cursor.com/install -fsS | bash`) the
  first time you run the script in an interactive terminal. The agent also
  needs to be authenticated once before it can run headlessly:

  ```bash
  agent login
  # ...or, for CI / fully non-interactive use:
  export CURSOR_API_KEY=...
  ```

  Either way, make sure `~/.local/bin` is on your PATH (the Cursor installer
  drops the binary there). If you don't already export it:

  ```bash
  echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.zshrc
  ```

  Verify: `agent --version`.

  Non-interactive sessions (`CI` set or no TTY) will not auto-install; they
  print the command and exit non-zero so the caller can install it explicitly.

## Install

```bash
git clone <this repo>  ~/Documents/roastme   # or wherever
ln -s ~/Documents/roastme/roastme.sh ~/.local/bin/roastme
chmod +x ~/Documents/roastme/roastme.sh
# (confirm ~/.local/bin is on your PATH)
```

## Usage

`cd` into the repo whose PRs you want to roast, then:

```bash
roastme                 # fetch + analyze (default 30 days)
roastme --days 60       # custom window
roastme --fetch-only    # just refresh out/comments.md
roastme --analyze-only  # re-run analysis on existing comments
```

The repo and user are auto-detected from your current directory's git remote
and your `gh` login. To target a different repo without `cd`-ing, set
`GH_REPO=owner/name` before running.

## Tuning

- Extra bot logins to ignore: append to the `BOTS=( ... )` array in
  `fetch.sh`.
- Prompt tweaks (themes, tone, file shape): edit `prompts/analyze.md`. Changes
  only affect the analyze step, so you can iterate without hitting GitHub
  again via `roastme --analyze-only`.

## Layout

```text
roastme/
  roastme.sh        # entry point (flags + orchestration)
  fetch.sh          # gh + jq -> out/comments.md
  analyze.sh        # agent -p --force -> out/lessons.md
  lib/
    print.sh        # stdio colour helpers
  prompts/
    analyze.md      # prompt template passed to the agent
  out/              # gitignored
    comments.md
    lessons.md
```

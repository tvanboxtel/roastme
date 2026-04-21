# Roastme analysis

You are helping me (the repo author) turn recent reviewer feedback on my PRs into
a short, actionable lessons file that I can paste into my Cursor User Rules.

## Inputs

- `{{COMMENTS_FILE}}` — human review/conversation comments on my recent PRs,
  grouped by PR. Each entry has author, kind (inline / review / conversation),
  timestamp, file:line when inline, and the comment body. The top of the file
  has a metadata block with the repo name, my username, the window length, and
  the counts.
- `{{LESSONS_FILE}}` — previous output of this script, **if it exists**. If
  present, treat it as the current baseline and merge rather than replace.

## What to do

1. **Read** `{{COMMENTS_FILE}}` in full. If it is empty or says "no PRs / no
   comments", write a one-line `{{LESSONS_FILE}}` saying so and stop.
2. **Cluster** the comments into a small number of themes. Prefer the axes
   already used in my existing lessons file (if present) when they fit; invent
   new ones only when needed. Typical axes when the repo is `plancraft`:
   - General / complexity / scope discipline
   - Workspace & Firestore repository code (types colocation, id helpers,
     stack validators, narrowing at boundaries)
   - Subscription / `pkgs/types` / merge helpers
   - Phone assistant and app frontend (React, Octoflow, Tailwind, modals)
   - Translations (`docs/translations.md`)
   - Analytics and tests (`docs/event-tracking.md`, `mockMixpanel`, `getByRole`,
     Suspense, `modalAtoms`, `createTestBench`, fake timers)
   - API / logging (warnings vs errors, no-log-and-throw)

   For other repos, derive themes from the comments themselves.
3. **Distill** each cluster into a handful of crisp bullets addressed to me in
   first person ("Do X", "Prefer Y over Z"). Keep reviewers' own phrasing where
   it's tight. Skip:
   - pure approvals ("LGTM", "nice")
   - purely procedural comments ("please rebase", "CI is red")
   - nits you've already seen resolved in a later comment on the same thread
   - one-off issues that aren't a pattern (mention only if they show up twice+)
4. **Merge with the existing lessons file** (if present):
   - Keep rules that still have supporting evidence in the new comments or that
     are foundational.
   - Refine wording when new feedback clarifies or contradicts a rule.
   - Add new rules for themes that didn't exist before.
   - If a rule no longer has supporting evidence anywhere, drop it silently
     (don't annotate removals — the git log is enough).
5. **Write** the output to `{{LESSONS_FILE}}` in this shape (replace `<repo>`
   with the short repo name from the metadata block, e.g. `plancraft`):

   ```markdown
   # Roastme lessons

   _Generated from reviewer comments on @<me>'s PRs in <repo> over the last <N> days._
   _Source: {{COMMENTS_FILE}} (<M> comments across <K> PRs)._

   ## When I work in <repo>:

   ### <Theme 1>

   - rule
   - rule

   ### <Theme 2>

   - rule
   ```

   Use the metadata block at the top of `{{COMMENTS_FILE}}` for the `<me>`,
   `<repo>`, `<N>`, `<M>`, `<K>` values. Keep the whole file under ~150 lines
   when possible — terse beats exhaustive.

6. **Print to stdout** a short summary at the end:
   - total comments analyzed
   - top 5 recurring themes, one line each
   - the path of the file you wrote

## Style constraints

- No emojis.
- No narrative filler ("Here are the lessons:"). Just the rules.
- Prefer code-style backticks for file paths, symbol names, and config keys.
- Don't invent repo conventions that aren't evidenced in the comments or the
  repo's own `AGENTS.md` / `docs/*.md`.
- Do not modify any file other than `{{LESSONS_FILE}}`.

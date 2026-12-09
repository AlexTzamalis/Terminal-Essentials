---
name: commit
description: Commit the current work with the next numbered commit message ([#NNN]: subject) and push it, following Alex's git rules.
argument-hint: "[optional subject] [--no-push]"
disable-model-invocation: true
---

Commit and push the current work in this repository.

Arguments: `$ARGUMENTS` (an optional subject line, and/or `--no-push` to skip pushing).

## Steps

1. Run `git status --short` and `git diff --stat` (plus `git diff --staged --stat`). If there is nothing to commit, say so and stop.
2. Decide what goes into the commit:
   - If files are already staged, commit only those.
   - Otherwise stage the changed files that belong to the work just done. Never stage secrets or local-only files (`.env*`, `*credentials*`, `*.key`, `.claude/settings.local.json`, build output, logs). If unsure about a file, leave it out and mention it.
3. Find the number and format from this repo's history: `git log --all --format=%s -n 200`.
   - Next number = highest `#NNN` found + 1, keeping the same zero padding as recent commits.
   - Format: `[#NNN]: <subject>` by default. If the recent history uses `#NNN <subject>` instead, follow that.
   - No numbered commits yet: start at `[#001]: ...`.
4. Subject: use the argument if given, otherwise write one short line (imperative, lowercase start is fine, no trailing period, under ~70 chars) that says what changed. No body. No Co-Authored-By or any other trailer.
5. `git commit -m "<subject>"`. If a hook fails, fix the cause and commit again; never use `--no-verify`.
6. Unless `--no-push` was given: `git push` (set upstream with `git push -u origin <branch>` if there is none). Never force-push. If the branch is behind, report it instead of rebasing or forcing.
7. Report in one or two lines: the commit subject, the short hash, and whether it was pushed.

Ask first instead of committing if the change touches live/production data, deletes a feature, or includes something that looks like a secret.

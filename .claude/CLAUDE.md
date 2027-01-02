# MJUX agent instructions

Read the [repository agent instructions](../AGENTS.md) before starting.

## Git policy for every task

**Use `main` only. Never create or publish another branch**, including for experiments, paused work, checkpoints or handoffs. Follow the [branch policy](NO_BRANCHES.md).

- Check `git status --short --branch` and `git branch --show-current` before changes. Preserve local work. If on another branch or a detached HEAD, resolve that safely before editing.
- Update `main` with `git pull --ff-only origin main`. If it diverges, preserve both histories and report the conflict.
- Commit and push only with user authorization. Commit directly to `main` and push with `git push origin main:main`. Verify the remote commit. Never bypass the hooks or ruleset.

## Development policy for every task

**No legacy implementations or backward compatibility.** Follow the [current contract policy](NO_LEGACY.md) across AIX, JCore and MJUX.

- Replace superseded behavior and update all affected producers and consumers in the same task.
- Remove obsolete code, aliases, compatibility shims and fallback paths for retired formats. Reject retired inputs explicitly.
- Verify the current contract across affected repositories. Keep any required one-time data conversion in a forward migration.

## Documentation policy for every discussion

**Record every project discussion and decision in the [repository discussion log](../doc/discussions.md).** Read the relevant entries before continuing a topic. Update the log before the final reply or handoff, including for questions, design reviews and discussions without code changes.

- Date each topic. Summarize the question, options, reasoning, outcome and open points. Distinguish proposals, agreed decisions, rejected options and deferred work from verified implementation.
- When a decision changes, preserve the earlier reasoning and link to its replacement. Update affected specifications and handoffs. Link supporting mockups, examples and verification evidence using repository-relative paths.
- For work spanning AIX, JCore and MJUX, record the shared decision and its local impact in each affected repository. Keep the full discussion in the owning repository and identify it in the others.
- Keep project records in Git-visible files. Never use Codex or Claude caches, local memory, chat history or temporary directories as project documentation. Omit secrets and private data. Verify the links and Git status, then point the user to the record. Commit and push only with user authorization.

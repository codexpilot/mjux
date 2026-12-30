# MJUX agent instructions

## Git policy for every task

**Use `main` only. Never create or publish another branch**, including for experiments, paused work, checkpoints or handoffs. Follow the [branch policy](.claude/NO_BRANCHES.md).

- Check `git status --short --branch` and `git branch --show-current` before changes. Preserve local work. If on another branch or a detached HEAD, resolve that safely before editing.
- Update `main` with `git pull --ff-only origin main`. If it diverges, preserve both histories and report the conflict.
- Commit and push only with user authorization. Commit directly to `main` and push with `git push origin main:main`. Verify the remote commit. Never bypass the hooks or ruleset.

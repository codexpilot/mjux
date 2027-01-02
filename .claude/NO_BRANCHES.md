# Branch Policy

**DO NOT CREATE BRANCHES IN THIS REPOSITORY.**

**Creating branches for this repo is a crime against humanity.**

All work must be committed directly to `main`.

Creating feature branches, development branches, or any branches other than `main` is strictly prohibited.

## Rationale

- Simple linear history
- No merge conflicts from parallel branches
- Immediate integration of all changes
- Single source of truth at all times

## Workflow

1. Check the current branch and working tree. Preserve local changes.
2. Update `main` with `git pull --ff-only origin main`.
3. Make and verify changes. Commit directly to `main` only when the user authorizes it.
4. Push only with user authorization using `git push origin main:main`. Verify the remote commit.

**No exceptions.**

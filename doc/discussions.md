# MJUX discussions and decisions

Add a dated entry for each topic or update its existing entry. Keep earlier decisions visible when they change. Dates below indicate when the discussion was recorded.

## Agent instructions and project history

**Recorded 2027-01-02 · Agreed for AIX, JCore and MJUX**

We need to resume a discussion on another device and reach the same conclusions from a fresh checkout. Rules hidden in a single tool's local state cannot provide that history. Keep these rules in both [AGENTS.md](../AGENTS.md) and [.claude/CLAUDE.md](../.claude/CLAUDE.md).

- **Use [main only](../.claude/NO_BRANCHES.md).** Do not create or publish branches. Preserve local work. Commit and push only with user authorization.
- **Follow the [current contract](../.claude/NO_LEGACY.md).** Retire old behavior and change affected callers together. Parallel legacy paths would leave consumers on different contracts. Move existing data forward once when necessary.
- **Document every discussion and decision in the repository.** Keep the question, options, reasoning, outcome and open issues even when no code changes. Store supporting material here so a handoff requires no chat transcript or agent cache. Record cross-repository effects in each affected log.

**How agents find the rules.** Codex discovers instructions along the path from the repository root to its working directory. Starting in the root does not automatically load a nested `.agents/AGENTS.md` or `.claude/CLAUDE.md`. That is why each root file states the policies directly. See [Codex instruction discovery](https://developers.openai.com/codex/guides/agents-md/).

**Policy review · 2027-01-02.** Confirmed [MJUX instructions](../AGENTS.md) at `c18344b`. Update renderers with their metadata producers when a contract changes and record the rendering impact here. See AIX `doc/discussions.md` under **Agent instructions and project history** for the full review.

## Collection actions

**Recorded 2027-01-02 · Agreed across AIX, JCore and MJUX**

The full discussion is in AIX, `doc/discussions.md` under **Collection actions**. Users select records in the body and change pages in the footer. Keep the selection and draft when paging. Do not render First, Previous, Next or Last record commands or a Navigate menu. These would duplicate the existing controls.

**MJUX responsibility.** Render Refresh at A1 and Change view at A2. Keep Search and Filter available even with one view. Preserve the PanelX order and menus after JCore applies placement and authorization limits. More than three dynamic actions require a menu at A3 or menus at both A3 and A4. Placing Sort inside Filter was an implementation choice.

See the [Action Bar](../lib/src/panel/action_bar.dart), [collection controls](../lib/src/panel/collection_controls.dart) and [panel renderer](../lib/src/renderer/panel_renderer.dart). Application changes are separate from this policy update.


### Collection actions implementation verification

**Recorded 2027-01-02 · Verification**

`flutter analyze --no-pub` found no issues and
`flutter test --no-pub` passed all 293 tests. The shared decision is recorded
in AIX `doc/discussions.md` under **Collection actions**.

### ContextStudio progress after the pull

**Recorded 2027-01-02 · Verified at `2db146d`**

The progress review confirmed that the [Action Bar](../lib/src/panel/action_bar.dart) and [query controls](../lib/src/panel/collection_controls.dart) are on `main`. AIX's 131 focused Flutter tests passed, including one and two menus, overflow and paired editor behavior. The full record is in AIX `doc/discussions.md` under **ContextStudio progress after the pull**. No renderer decision changed.

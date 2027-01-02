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

## Where DivisionX controls appear

**2027-01-02 · Proposal.** The [panel title menu](../lib/src/panel/record_data_panel.dart) already lists permitted placement choices when a slot can switch. Reusing it keeps placement controls near their target. See the [decision](#divisionx-title-popup).

### DivisionX title popup

**2027-01-02 · Agreed design.** Show DivisionX actions in the popup opened from the visible panel title. Keep the PanelX Action Bar independent, including Collection A2. The specific commands remain open. No renderer change. See AIX `doc/discussions.md` under **DivisionX title popup** for the full record.

## L5 layout

**2027-01-02 · Agreed geometry.** L5 places a full-width panel above four equally sized panels in a 2 × 2 grid. The [layout defaults](../lib/src/workspace/surface_layout_defaults.dart) have no L5 entry yet. See AIX `doc/discussions.md` under **Agreed L5 geometry** for the decision replacing the three-column proposal.

**2027-01-02 · Agreed height allocation.** Allow an independent height for the top panel. Subtract that height and horizontal dividers once, then split the remaining height equally between the two lower rows. See AIX `doc/discussions.md` under **L5 height allocation**.

**2027-01-02 · Agreed height units.** A fixed dp height or a percentage of available height can size the top panel. Recalculate the percentage on resize and keep both lower rows equal in either case. See AIX `doc/discussions.md` under **L5 height units**.

**2027-01-02 · Superseded default and minimum.** The original rule used one Action Bar height for both. See the [revised sizing decision](#revised-l5-default-and-minimum-height).

**2027-01-02 · Superseded presentation.** The original minimum left room only for title and actions. The [visible body decision](#l5-body-at-minimum-height) keeps the actions inline and adds a body below them.

**2027-01-02 · Agreed overflow.** At A’s minimum height, keep the title and DivisionX popup trigger outside the horizontal scroll area. Scroll the [inline actions](../lib/src/panel/action_bar.dart) within the remaining width to keep the controls on one row. See AIX `doc/discussions.md` under **L5 horizontal overflow**.

### Revised L5 default and minimum height

**2027-01-02 · Agreed design.** Use twice the [resolved Action Bar height](../lib/src/workspace/dock_geometry.dart) for A’s default and minimum. A 50 dp bar yields a 100 dp panel with one row of title and actions. Split the remaining height equally between the two lower rows. See AIX `doc/discussions.md` under **Revised L5 default and minimum height**. No renderer change.

### L5 body at minimum height

**2027-01-02 · Agreed design.** At the standard minimum, reserve 50 dp for A’s fixed title and inline actions and 50 dp for the visible body below. The [panel frame](../lib/src/panel/panel_frame.dart) must keep overflowing actions within the header to preserve the body’s height. See AIX `doc/discussions.md` under **L5 body at minimum height**. No renderer change.

### L5 body above minimum height

**2027-01-02 · Agreed design.** Keep A’s title and inline actions in a fixed 50 dp header as A grows. The body fills the remaining height. Overflowing actions continue to scroll horizontally within the header. See AIX `doc/discussions.md` under **L5 body above minimum height**. No renderer change.

### L5 divider resizing

**2027-01-02 · Agreed design.** Users can resize A only by dragging the horizontal divider below it when the developer permits it. Keep automatic sizing active when dragging is disabled. Respect A’s minimum, keep its header fixed and share the remaining height equally between the two lower rows. See AIX `doc/discussions.md` under **L5 divider resizing**. No renderer change.

### L5 height clarification

**2027-01-02 · Clarification.** A’s standard 100 dp minimum and developer-controlled drag rule are settled. Available height for the two equal rows is a layout fit concern. No new resize control or renderer change was requested. See AIX `doc/discussions.md` under **L5 height clarification**.

### L5 developer sizing options

**2027-01-02 · Design discussion.** The proposed L5 choices are fixed height, automatic growth and growth up to a developer-defined limit. Fixed height disables dragging. When dragging is permitted, apply the same height bounds as automatic growth. See AIX `doc/discussions.md` under **L5 developer sizing options**. No renderer change.

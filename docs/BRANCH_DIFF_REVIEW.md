# Branch review

From a file in the repository, press `<leader>hv` or run `:BranchReview`. Use `:BranchReview origin/release` to choose a different target. Repeat the command or shortcut to exit. Only one review can be active at a time.

## 1. Choosing the comparison

The default is the local `origin/HEAD` symbolic ref. If it is absent, the command uses local `main` if present and otherwise tries `master`. It runs `git merge-base HEAD <target>` without fetching or changing branches. A missing ref or unrelated history leaves the existing view intact.

Neo-tree shows changes relative to that commit, including working tree changes. Gitsigns compares the contents of attached buffers in the same worktree, including edits you have yet to save. The base stays fixed until you exit. Restart the review after switching branches or rebasing.

## 2. Controls and restoration

| Key | Action |
| --- | --- |
| `<leader>hv` | Enter or leave review |
| `]h` / `[h` | Move to the next or previous hunk |
| `<leader>hd` | Preview the current hunk inline, including deleted lines |
| `<leader>hw` | Toggle word differences |
| `<leader>hp` | Preview the hunk in a popup |

The `<leader>hs` and `<leader>hr` shortcuts are disabled for the reviewed worktree. Other Git commands remain available, including Neo-tree actions that change files or the index.

[The review module](../lua/config/review.lua) remembers each buffer's old comparison and restores it on exit. Gitsigns line highlighting and word differences are global display settings. The module restores both and reopens a previously visible filesystem or Git status tree when you exit from the original tab. Gitsigns refreshes hidden buffers when you revisit them.

The integration uses plugin state from the locked Gitsigns and Neo-tree revisions. Run `sh tests/run.sh review` after upgrading either plugin.

## 3. Existing single-plugin options

These are alternatives considered during design.

### `axkirillov/unified.nvim` — closest single match
Inline, in-buffer unified diff with its **own file tree of changed files**, diff against
**any branch/commit** (`:Unified <ref>`), hunk navigation (`next_hunk`/`prev_hunk`), and
**live `auto_refresh`**. Essentially this workflow in one package.
**Gaps vs the vision**: uses its own tree panel (not neo-tree); gutter-sign based with
`DiffAdd`/`DiffDelete` groups rather than gitsigns' green line-highlight; no documented
"hide removals" toggle.

### `echasnovski/mini.diff` — best in-place overlay
`MiniDiff.toggle_overlay()` shows adds highlighted and deletions as virtual lines in
place, with `goto_hunk` navigation and live (debounced) updates.
**Gap**: default reference is the git index — diffing against an arbitrary branch needs a
**custom source** (an `attach` fn calling `set_ref_text`), which is exactly the
merge-base glue from §2, just inside mini.diff's model.

### `sindrets/diffview.nvim` — best "pull a branch and drill" panel
`:DiffviewOpen main...HEAD` gives a file panel of every changed file; `<tab>`/`<s-tab>`
cycle through them. The canonical branch-review tool.
**Gap**: split/side-by-side diff, **not** in-place green-in-buffer; a dedicated tabpage,
not your normal editing surface.

### `esmuellert/codediff.nvim` — VSCode-style
Two-tier (line + character) highlighting, side-by-side **or** inline layouts, compares
any rev (HEAD/commit/branch/tag). Heavier; closer to a review tool than a live working
aid.

---

## 4. What writing my own would look like

The honest gap none of the above fills: **a single toggle that unifies the file-tree
filter and the in-place inline diff under one branch base**, using *my* tree (neo-tree)
and gitsigns-grade in-buffer highlighting with toggle-able removals. unified.nvim is
closest but owns its tree and lacks the toggle-deleted/green-linehl polish.

So a custom plugin is **glue, not a diff engine** — the hard part (computing diffs,
rendering signs, virtual lines) is already solved by gitsigns/mini.diff. Building a diff
algorithm from scratch would be the wrong move.

### Two viable architectures

**A. Thin orchestrator over existing plugins (recommended).**
A `branch-review.nvim` that owns *state and coordination*, delegating rendering:

- **State**: current mode on/off, target branch, resolved merge-base, whether removals
  are shown. One module-level table.
- **Base resolution**: `git merge-base HEAD <target>`; re-resolve on `BufWritePost` /
  `FocusGained` so it tracks new commits. Cache per-repo.
- **Highlighting**: delegate to gitsigns `change_base` + `toggle_linehl` + `preview_hunk_inline`
  (or mini.diff with a custom source set to the merge-base blob).
- **Tree**: drive neo-tree's `git_status` source with `git_base`, refreshed when the base
  changes. (neo-tree exposes a Lua API / events to refresh sources.)
- **Navigation**: reuse gitsigns `nav_hunk`; optionally add "next changed *file*" that
  walks the tree's change set and opens the next file at its first hunk — the one
  genuinely new behavior worth writing.
- **Surface**: `:BranchReview [target]`, `:BranchReviewOff`, a `toggle`, and the
  `<leader>h*` keymaps from §2. Lazy-load on the command.

Effort: small. Risk: coupled to gitsigns/neo-tree internal-ish APIs (`change_base`,
source refresh), which can shift between versions.

**B. Standalone using Neovim diff primitives.**
Compute the change set with `git diff --name-only <base>` for the tree, and render
in-buffer diffs with `vim.diff()` (built-in) → extmarks for green adds + virtual lines
for removals, navigation via a hunk list. No dependency on gitsigns/neo-tree.

Effort: medium–large (re-implements sign/virtual-line rendering and a tree UI, or a
custom neo-tree source). Payoff: fully self-contained, exactly the desired UX, no
coupling. This is "rebuild a slice of gitsigns + a neo-tree source," so only worth it if
A proves too fragile.

# Branch review

Open a file in the worktree and press `<leader>hv`. Neo-tree lists changes since the branch point. Gitsigns highlights hunks in your editing buffers. Press the same shortcut to leave review.

## Choose a target

| Command | Effect |
| --- | --- |
| `:BranchReview` | Use the locally recorded `origin/HEAD`, then local `main`, then `master` |
| `:BranchReview origin/release` | Compare with the branch point of HEAD and the local remote-tracking ref `origin/release` |
| `:BranchReview` while active | Leave review, even when the command includes a ref |

Only one review can be active across all tabs and worktrees. To change the target, leave review first and then run the command with the new ref.

[The review module](../lua/config/review.lua) runs `git merge-base HEAD <target>`. It uses local refs and leaves the current branch untouched. Fetch first if you need newer remote history. A missing ref or unrelated history leaves the current view intact. The comparison commit stays fixed until you exit. Restart the review after switching branches or rebasing.

## Inspect changes

Neo-tree shows the working tree on disk. Gitsigns also sees unsaved edits in attached buffers, including files opened during review. If the tree and a hunk disagree, check whether the buffer has unsaved edits.

| Key | Action |
| --- | --- |
| `]h` / `[h` | Move to the next or previous hunk |
| `<leader>hd` | Preview the current hunk inline, including deleted lines |
| `<leader>hw` | Toggle word differences |
| `<leader>hp` | Preview the hunk in a popup |

**Review still allows writes.** The [Gitsigns mappings](../lua/plugins/gitsigns.lua) block staging and resetting hunks with `<leader>hs` and `<leader>hr` in the reviewed worktree. Other commands and Neo-tree actions can still change files or the index.

For a [side-by-side comparison](../README.md#git-history-and-side-by-side-diffs), open Diffview with `<leader>gd` or compare two refs with `:DiffviewOpen base..tip`. Diffview opens a separate tab.

## Leave review

Return to the original tab and press `<leader>hv` to restore a previously visible filesystem or Git status tree. Exiting from another tab ends the review without reopening the previous tree.

Gitsigns restores each participating buffer's previous comparison. Hidden buffers refresh when you revisit them. Line highlighting and word differences apply globally, so other repositories can show the display change during review. Both settings return to their previous values on exit.

## Maintenance

The implementation coordinates the existing Neo-tree and Gitsigns plugins. Neo-tree owns the tree and its per-worktree base. Gitsigns owns the hunk comparisons. The review module waits for the comparison changes to finish before toggling line highlighting, which triggers a refresh.

After updating either plugin, run `sh tests/run.sh review`. The [integration tests](../tests/review.lua) use a disposable repository with diverging branches. If restoration breaks, check the Gitsigns cache fields used by `M.attach` and Neo-tree's `git_base_by_worktree` state in `M.toggle` and `stop`.

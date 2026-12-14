# Plugin notes and maintenance

The [README](../README.md) lists shortcuts and language support. This guide explains where behavior is configured, which parts depend on plugin internals, and how to check a change. [The lockfile](../lazy-lock.json) pins plugin revisions. Homebrew tools and Mason packages have their own versions.

## Where to make a change

| Workflow | Configuration and behavior | Focused test groups |
| --- | --- | --- |
| [Markdown](../README.md#markdown-browser-preview) | [MdKite](../lua/plugins/mdkite.lua) starts a loopback preview on request. Treesitter highlights source in Neovim and Marksman handles links. | `editor servers` |
| [Formatting and linting](../README.md#editing-behavior) | [Conform](../lua/plugins/conform.lua) formats on save. [nvim-lint](../lua/plugins/lint.lua) checks the buffer, including unsaved changes. Both give SQLFluff the SQL file's directory and filename. | `format sql editing languages large` |
| [Code intelligence](../README.md#code-intelligence) | [LSP configuration](../lua/plugins/lsp.lua) manages client capabilities, folds, navigation and nvim-navic. Telescope finds workspace symbols. | `servers intelligence` |
| [Project commands](../README.md#build-run-and-test) | [The project runner](../lua/config/project.lua) resolves roots and handles quickfix, cancellation, shells, sessions and dotenv values. [vim-test](../lua/plugins/test.lua) can replay a test from another root and receives no loaded dotenv values. | `workflows isolation hardening` |
| [Interactive tests](../README.md#interactive-tests) | [Neotest](../lua/plugins/neotest.lua) discovers Go and pytest tests. [nvim-dap](../lua/plugins/dap.lua) handles breakpoints. [Go coverage](../lua/plugins/coverage.lua) uses the project runner. | `interactive debug isolation` |
| [SQL](../README.md#sql-execution) and [HTTP](../README.md#http-requests) | [Dadbod](../lua/plugins/database.lua) executes whole buffers or selected lines. [The HTTP client](../lua/config/http.lua) passes request data to curl over stdin. | `developer transitions` |
| [Branch review](BRANCH_DIFF_REVIEW.md) | Gitsigns and Neo-tree share a merge base. Diffview handles side-by-side comparisons. | `review` |
| [Navigation](../README.md#project-navigation) and [editing](../README.md#structural-editing) | Telescope and Flash handle jumps and search. grug-far previews replacements. Treesitter text objects, nvim-surround and nvim-ts-autotag handle structural edits. | `navigation editing experience` |

Run one or more groups from the repository root, for example `sh tests/run.sh sql developer transitions`. The [test guide](../tests/README.md) describes the fixtures and prerequisites.

## Filetype shortcuts

Use [config.filekeys](../lua/config/filekeys.lua) for actions that belong to a buffer only while it has a particular filetype. Register plugin actions in the spec's `init` function and keep the plugin lazy through `cmd` or a deferred `require`. See [SQL](../lua/plugins/database.lua) for normal and visual commands and [Go coverage](../lua/plugins/coverage.lua) for a callback.

A lazy key handler can replay a shortcut after the buffer changes filetype. Its original mapping can survive that change and trigger itself again. The shared handler removes only mappings it owns, preserves buffer-local replacements and checks the current filetype before dispatch. Global plugin shortcuts still use the spec's `keys` field.

For a new filetype action, add a description, update [which-key](../lua/plugins/which-key.lua) if it introduces a group, document the shortcut, and cover the filetype in [the mapping audit](../tests/keymaps.lua) and [transition tests](../tests/transitions.lua).

## Upgrade checks

- **Go coverage** depends on the Go adapter's report format. It expands module-relative paths before the plugin caches results. Check two modules containing the same filename, including the case where only the other module's file is open.
- **Neotest** can stream a failure before its output is complete. The interactive tests wait for final results before opening the output window.
- **Markdown** tests fetch the loopback page and verify live and manual updates. For a browser check, open a trusted Markdown file, press `<leader>mp`, edit a heading without saving, then try `<leader>mr`. Confirm the browser updates and the editor keeps the source visible. Toggle the preview off when done.
- **Plugin updates** can be tried with `make test-updates` in a disposable installation. Review the revision changes before adopting them. Run `make test-clean` and `make test-compat` against the selected lockfile.

## Alternatives considered

Neovim already provides commenting with `gcc` and `gc{motion}`. Completion currently uses nvim-cmp with LuaSnip and friendly-snippets. A change to native completion or blink.cmp would need to preserve snippet expansion, placeholder navigation and completion shortcuts. For a Telescope replacement, check project-root searches, recent projects and LSP symbol selection. The dashboard and notifications use [snacks.nvim](../lua/plugins/snacks.lua).

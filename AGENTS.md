# AGENTS.md

Guidelines for working on this Neovim configuration.

## Project Overview

Personal Neovim config using lazy.nvim as the plugin manager. Requires Neovim >= 0.12 for editing and >= 0.12.7 for debugging and the full test suite. All config is in Lua.

## Structure

- `init.lua` -- Entry point, loads config modules in order: options, keys, automds, lazy
- `lua/config/` -- Core settings (options, keymaps, autocommands, lazy.nvim bootstrap)
- `lua/plugins/` -- One file per plugin (or plugin group). lazy.nvim auto-imports all files in this directory.
- `colors/` -- Custom colorscheme variants (e.g., gruvbox-material with preset background/contrast combos). Each file sets globals and sources the upstream colorscheme file directly.

## Conventions

- **One plugin per file** in `lua/plugins/`. The filename should match the plugin's purpose (e.g., `lsp.lua`, `cmp.lua`).
- **Lazy loading**: Plugins should lazy-load where possible using `event`, `cmd`, `keys`, or `ft`.
- **Leader key** is `<Space>`, set in `lua/config/options.lua` before lazy.nvim loads.
- **Keymaps**: Global keymaps go in `lua/config/keys.lua`. Plugin-specific keymaps go in the plugin's spec. Use `keys` for global shortcuts and `config.filekeys` in `init` for filetype-specific actions. Keep commands lazy and cover filetype changes in `tests/transitions.lua`. See [plugin notes](docs/PLUGIN_NOTES.md#filetype-shortcuts).
- **LSP servers** use the Neovim 0.11 API (`vim.lsp.config` / `vim.lsp.enable`). Mason handles installation (`ensure_installed`), server configuration is done directly with `vim.lsp.config()` in `lua/plugins/lsp.lua`.
- **Formatters** are managed by conform.nvim in `lua/plugins/conform.lua`. Add new formatters to `formatters_by_ft`.
- **Linters** are managed by nvim-lint in `lua/plugins/lint.lua`. Add new linters to `linters_by_ft`.
- **Treesitter parsers**: Add new languages to `tools.parsers` in `lua/plugins/treesitter.lua`.

## Current Language Support

- **C/C++**: clangd (Homebrew LLVM on macOS, PATH on Linux) + clang-format (formatter) + treesitter
- **Go**: gopls (LSP) + gofmt (formatter) + treesitter
- **Lua**: lua_ls (LSP, configured for Neovim API) + stylua (formatter) + treesitter
- **Python**: pyright (LSP) + ruff_format / ruff_organize_imports (formatter) + ruff (linter) + treesitter
- **Rust**: rust_analyzer (LSP) + rustfmt (formatter) + treesitter
- **SQL**: sqls (LSP) + sqlfluff (formatter + linter) + treesitter
- **GraphQL**: graphql (LSP) + treesitter
- **Zig**: zls (LSP) + zigfmt (formatter, uses `zig fmt`) + treesitter
- **TypeScript/JavaScript**: ts_ls (LSP, with inlay hints and formatting fallback) + Prettier and eslint_d in configured projects + treesitter
- **Protobuf**: buf_ls (LSP, runs off the system `buf` binary — not Mason) + treesitter (`proto`)
- **Shell**: bashls (LSP) + ShellCheck (linter for sh and bash) + treesitter
- **TOML, CMake, JSON/JSONC and YAML**: taplo, neocmake, jsonls and yamlls respectively + SchemaStore for JSON and YAML + treesitter
- **Treesitter-only** (parsers installed, no LSP wired up): vim, vimdoc, html, css
- **Markdown**: marksman (LSP) + treesitter for source highlighting + mdkite.nvim for browser-only preview (`lua/plugins/mdkite.lua`); no formatter

## Adding a New Language

1. For Mason-managed servers, add the LSP server to `ensure_installed` in `lua/plugins/lsp.lua` (mason-lspconfig spec)
2. Add `vim.lsp.config("server", { ... })` if the server needs custom settings
3. Add the server name to the `vim.lsp.enable()` call
4. Add the treesitter parser to `tools.parsers` in `lua/plugins/treesitter.lua`
5. Add a formatter to `formatters_by_ft` in `lua/plugins/conform.lua` if needed
6. Add a linter to `linters_by_ft` and the matching filetype to `ft` in `lua/plugins/lint.lua` if needed
7. Update the language table, test fixtures and the server inventory in `tests/run.lua` when adding a server.

## Important: Use Current APIs

This config targets Neovim >= 0.12 and pins plugin revisions in `lazy-lock.json`. Do NOT use deprecated or removed APIs:

- **nvim-treesitter**: The `require("nvim-treesitter.configs").setup()` module no longer exists. The plugin only handles parser installation now. Use `vim.treesitter.start()` for highlighting (built into Neovim).
- **LSP**: Use `vim.lsp.config()` / `vim.lsp.enable()`, NOT the old `lspconfig[server].setup()` pattern.
- **General rule**: When in doubt, read the existing config files first to see which APIs are already in use. Do not assume pre-0.11 patterns.

## Validation

Run `make test-all` for local regression checks. On Ubuntu x86-64 or Apple Silicon macOS, use `make test-clean` for a fresh locked installation and `make test-compat` for both minimum versions. See `tests/README.md` for dependencies and isolated test groups.

## Style

- Keep plugin configs minimal -- prefer `opts = {}` over `config = function()` when possible
- No unnecessary abstractions or wrapper functions
- Use the `desc` field on all keymaps for which-key integration

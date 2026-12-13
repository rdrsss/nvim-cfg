# nvim-cfg

Personal Neovim configuration built with [lazy.nvim](https://github.com/folke/lazy.nvim).

This is my personal setup for **Apple Silicon macOS with Homebrew**. Other platforms need adjustments, especially the hardcoded clangd path in `lua/plugins/lsp.lua`.

## Requirements

- Neovim >= 0.12 (required by the locked nvim-treesitter version)
- Xcode Command Line Tools (`xcode-select --install`) for `make` and a C compiler — needed to build telescope-fzf-native and treesitter parsers

### System dependencies

Mason installs lua_ls, gopls, rust_analyzer, pyright, sqls, graphql, zls and ts_ls. The explicit list in `lua/plugins/lsp.lua` controls which servers Neovim enables.

- **Zig** uses `/opt/homebrew/bin/zls` when available, with Mason as a fallback. Keep ZLS and Zig on the same major and minor version.
- **C/C++** uses Homebrew LLVM's `/opt/homebrew/opt/llvm/bin/clangd` to match the local compiler and avoid C++20 module PCM compatibility issues.
- **Protobuf** uses Homebrew's `buf` for buf_ls because Mason's `buf-language-server` package is archived.

Everything else — formatters, language runtimes invoked by those formatters, and the search tools Telescope shells out to — must be installed on the system:

| Tool | Purpose |
|------|---------|
| `neovim` | The editor itself |
| `git` | Required by lazy.nvim and gitsigns |
| `node` | Node.js and npm for Mason's pyright, GraphQL, and TypeScript servers |
| `tree-sitter-cli` | Treesitter parser installation (>= 0.26.1; `tree-sitter` alone installs only the library) |
| `gh` | GitHub CLI for Octo; requires authentication |
| `ripgrep` | Telescope live grep |
| `fd` | Telescope file finder (faster than the fallback) |
| `llvm` | Provides `clangd` and `clang-format` for C/C++ |
| `go` | Provides `gofmt`, and the Go toolchain used by gopls |
| `rust` | Provides `rustfmt` and the Rust toolchain used by rust_analyzer |
| `zls` | Preferred language server for Homebrew Zig |
| `zig` | Provides `zig fmt` (invoked by conform's `zigfmt`) and the compiler used by zls |
| `buf` | Provides `buf_ls`, the Protobuf language server (Mason's package is archived) |
| `stylua` | Lua formatter |
| `ruff` | Python linting, formatting and import sorting |
| `shellcheck` | Shell script linting |
| `sqlfluff` | SQL formatter and linter |
| `font-jetbrains-mono-nerd-font` | A Nerd Font for icons, including the code block language icons from render-markdown (Homebrew cask) |

Install everything with Homebrew in one shot:

```sh
brew install neovim git node tree-sitter-cli gh ripgrep fd llvm go rust zig zls buf stylua ruff shellcheck sqlfluff
brew install --cask font-jetbrains-mono-nerd-font
```

LLVM is keg-only. Add its binaries to your shell's PATH (for zsh, put this in `~/.zshrc`), then restart your shell before launching Neovim:

```sh
export PATH="/opt/homebrew/opt/llvm/bin:$PATH"
```

This lets Conform find `clang-format`. clangd itself uses the absolute Homebrew path.

Authenticate Octo's GitHub CLI dependency:

```sh
gh auth login
```

After installing the Nerd Font, set it as your terminal's font.

### Markdown dependencies

For Markdown, render-markdown.nvim uses the treesitter `markdown`, `markdown_inline`, `html` and `yaml` parsers and `nvim-web-devicons`. This config installs them all.

Optional LaTeX rendering requires the treesitter `latex` parser and either `libtexprintf` or `pylatexenc`. Install these separately.

## Installation

Back up any existing config, then clone:

```sh
git clone https://github.com/rdrsss/nvim-cfg ~/.config/nvim
```

Open Neovim and lazy.nvim will bootstrap itself and install all plugins automatically.

Parser and LSP installation may take a moment on the first launch. Use `:checkhealth nvim-treesitter`, `:checkhealth mason`, `:Mason`, and `:ConformInfo` to inspect setup problems.

## Testing

Run `make test-all` to check the configuration, plugins and installed language tools. See the [test guide](tests/README.md) for individual suites and prerequisites.

## Editing behavior

Supported buffers format before saving with a one-second timeout, extended to three seconds for SQL. `<leader>cf` formats manually and asynchronously. Both use an attached LSP formatter when no configured external formatter is available. This covers JavaScript and TypeScript through ts_ls and Protobuf through buf_ls.

Use `<leader>tf` to toggle automatic formatting for the current buffer. Manual formatting still works while it is disabled. Ruff, ShellCheck and SQLFluff check the buffer on filetype detection, leaving insert mode and saving.

SQLFluff uses the SQL file's directory and filename for both formatting and linting. Put a `.sqlfluff` file in the project root or a subdirectory such as `db/`. For PostgreSQL, the minimal file is

```ini
[sqlfluff]
dialect = postgres
```

Choose the dialect for your database. Missing dialect errors appear as diagnostics. The sqls language server needs separate connection settings for database-backed features.

Inlay hints start disabled. Toggle them per buffer with `<leader>th` when the attached server supports them. The language table lists explicit hint settings. Other servers, including lua_ls and rust_analyzer, can supply hints using their defaults.

Persistent undo and swap recovery are enabled. After a crash, use `:recover` to inspect unsaved changes.

Project-local config is enabled with `exrc`: Neovim can load `.nvim.lua`, `.nvimrc`, or `.exrc` from the current directory and its parents after a trust prompt. Use `:trust` to manage approval; trusted Lua config can execute code.

For C++ modules, clangd uses the compilation database at each client's project root. If `compile_commands.json` is a symlink into a build directory, its resolved directory is passed to clangd. When no root-level database exists, clangd uses its normal discovery behavior. Build with the matching Homebrew LLVM toolchain for module compatibility.

## Structure

```
init.lua                  -- Entry point
lua/
  config/
    review.lua            -- Branch comparison and restoration
    options.lua           -- Editor options (tabs, search, UI, etc.)
    keys.lua              -- Global keymaps
    automds.lua           -- Autocommands
    lazy.lua              -- lazy.nvim bootstrap
  plugins/
    autopairs.lua         -- Auto-close brackets/parens/quotes
    cmp.lua               -- Completion (nvim-cmp + LuaSnip)
    colorscheme.lua       -- Colorschemes (kanagawa, rose-pine, catppuccin, gruvbox-material)
    conform.lua           -- Formatting (clang-format, gofmt, stylua, ruff, rustfmt, sqlfluff, zigfmt)
    gitsigns.lua          -- Git hunk signs and actions
    lint.lua              -- SQLFluff, Ruff and ShellCheck
    lsp.lua               -- LSP via Mason + vim.lsp.config (lua_ls, gopls, clangd, rust_analyzer, pyright, sqls, graphql, zls, ts_ls, buf_ls) + inlay hints
    lualine.lua           -- Status line
    neo-tree.lua          -- File explorer
    octo.lua              -- GitHub issues & PRs (:Octo)
    render-markdown.lua   -- In-buffer markdown rendering (:RenderMarkdown)
    surround.lua          -- Add, replace and remove surrounding pairs
    textobjects.lua       -- Structural selections and motions
    telescope.lua         -- Fuzzy finder (with fzf-native)
    treesitter.lua        -- Syntax highlighting
    which-key.lua         -- Keymap hints
  colors/
    gruvbox-material-{hard,medium,soft}-{dark,light}.lua  -- Gruvbox Material variants
```

## Colorschemes

The default colorscheme is **kanagawa-wave**. The following are installed and available via `:colorscheme`:

- `kanagawa-wave` (default), `kanagawa-dragon`, `kanagawa-lotus`
- `rose-pine`, `rose-pine-moon`, `rose-pine-dawn`
- `catppuccin`, `catppuccin-latte`, `catppuccin-frappe`, `catppuccin-macchiato`, `catppuccin-mocha`
- `gruvbox-material-hard-dark`, `gruvbox-material-hard-light`
- `gruvbox-material-medium-dark`, `gruvbox-material-medium-light`
- `gruvbox-material-soft-dark`, `gruvbox-material-soft-light`

The gruvbox-material variants are custom `colors/` files that set the background/contrast globals and source the upstream colorscheme directly.

## Keymaps

Leader key is `<Space>`.

### General

| Key | Action |
|-----|--------|
| `<C-h/j/k/l>` | Navigate between windows |
| `<S-h>` / `<S-l>` | Previous / next buffer |
| `<C-d>` / `<C-u>` | Half page down/up (centered) |
| `<leader>/` or `<Esc>` | Clear search highlight |
| `J` / `K` (visual) | Move selected lines down/up |

### Structural editing

| Key | Action |
|-----|--------|
| `af` / `if` | Around / inside a function |
| `ac` / `ic` | Around / inside a class |
| `aa` / `ia` | Around / inside a parameter or argument |
| `]m` / `[m` | Next / previous function |
| `]a` / `[a` | Next / previous parameter |
| `ysiw)` | Wrap the current word in parentheses |
| `cs)]` | Replace surrounding parentheses with brackets |
| `ds]` | Remove surrounding brackets |
| `S"` (visual) | Wrap the selection in quotes |

Text objects work in Visual mode and with operators. For example, `yif` copies the body of a function. Available objects depend on the language's Treesitter queries.

### Diagnostics

| Key | Action |
|-----|--------|
| `]e` / `[e` | Next / previous error, skipping warnings |
| `<leader>xl` | Current buffer diagnostics in the location list |
| `<leader>xq` | All known diagnostics in the quickfix list |
| `:lclose` / `:cclose` | Close the location list / quickfix list |

### Plugins

| Key | Action |
|-----|--------|
| `<leader>e` | Toggle Neo-tree file explorer |
| `<leader>cf` | Format buffer |
| `<leader>tf` | Toggle format on save for this buffer |

### Telescope

| Key | Action |
|-----|--------|
| `<leader>ff` | Find files |
| `<leader>fg` | Live grep |
| `<leader>fw` | Search word under cursor |
| `<leader>fb` | Buffers |
| `<leader>fo` | Recent files |
| `<leader>fs` | Document symbols (LSP) |
| `<leader>fd` | Workspace diagnostics |
| `<leader>fr` | Resume last search |
| `<leader>fh` | Help tags |

### LSP (active when a server is attached)

| Key | Action |
|-----|--------|
| `gd` | Go to definition |
| `gy` | Go to type definition |
| `gi` | Go to implementation |
| `grr` | References (Neovim default) |
| `K` | Hover documentation |
| `<leader>ca` | Code action |
| `<leader>rn` | Rename symbol |
| `<leader>d` | Diagnostics float |
| `<leader>th` | Toggle inlay hints |

### Git (gitsigns)

| Key | Action |
|-----|--------|
| `]h` / `[h` | Next / previous hunk |
| `<leader>hs` | Stage hunk |
| `<leader>hr` | Reset hunk |
| `<leader>hp` | Preview hunk |
| `<leader>hb` | Toggle current-line blame |
| `<leader>hv` | Toggle branch review |
| `<leader>hd` | Preview the current hunk inline, including deletions |
| `<leader>hw` | Toggle word-level differences |

Use `:BranchReview [ref]` for a [branch-relative review](docs/BRANCH_DIFF_REVIEW.md). The default target is the locally recorded `origin/HEAD`, then local `main` or `master`. Press `<leader>hv` again to leave review. The stage and reset hunk shortcuts are disabled in the reviewed repository until you exit.

### GitHub (octo.nvim)

| Key | Action |
|-----|--------|
| `<leader>go` | Octo menu |
| `<leader>gi` | List issues |
| `<leader>gp` | List PRs |
| `<leader>gr` | Start PR review |
| `<leader>gS` | Search issues/PRs |

### Markdown (render-markdown.nvim)

`<leader>mt` renders markdown in the buffer (headings, code blocks with language icons, tables, checkboxes, callouts).

| Key | Action |
|-----|--------|
| `<leader>mt` | Toggle in-buffer rendering (markdown buffers) |

### Completion (insert mode)

| Key | Action |
|-----|--------|
| `<C-Space>` | Trigger completion |
| `<CR>` | Confirm selection |
| `<Tab>` / `<S-Tab>` | Next / previous item |

## Language Support

| Language | LSP | Formatter | Treesitter | Configured Inlay Hints |
|----------|-----|-----------|------------|-------------|
| C/C++ | clangd (Homebrew LLVM) | clang-format | yes | yes |
| Go | gopls | gofmt | yes | yes |
| Lua | lua_ls | stylua | yes | -- |
| Rust | rust_analyzer | rustfmt | yes | -- |
| SQL | sqls | sqlfluff | yes | -- |
| Python | pyright | ruff | yes | -- |
| Zig | zls | zigfmt (`zig fmt`) | yes | -- |
| GraphQL | graphql | -- | yes | -- |
| JS/TS (including JSX/TSX) | ts_ls | ts_ls (fallback) | yes | yes |
| Protobuf | buf_ls (system `buf`) | buf_ls (fallback) | yes | -- |
| HTML/CSS | -- | -- | yes | -- |
| Bash | -- | -- | yes | -- |
| JSON/YAML | -- | -- | yes | -- |
| Markdown | -- | -- | yes (+ render-markdown) | -- |

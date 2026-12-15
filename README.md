# nvim-cfg

Personal Neovim configuration built with [lazy.nvim](https://github.com/folke/lazy.nvim). See the [plugin maintenance guide](docs/PLUGIN_NOTES.md) for configuration files and focused tests.

I use **Apple Silicon macOS with Homebrew**. Continuous integration runs on Ubuntu 24.04 x86-64, with a weekly macOS check.

## Requirements

- Neovim >= 0.12 (use 0.12.7 or newer for debugging and the full test suite)
- Make and a C/C++ toolchain for telescope-fzf-native and Treesitter. Install the Xcode Command Line Tools on macOS or `build-essential` on Ubuntu.

### System dependencies

Mason installs lua_ls, gopls, rust_analyzer, pyright, sqls, graphql, zls, ts_ls, taplo, neocmake, jsonls, yamlls, bashls and marksman. The explicit list in `lua/plugins/lsp.lua` controls which servers Neovim enables.

- **Zig** uses `/opt/homebrew/bin/zls` on macOS or the system `zls` on Linux, with Mason as a fallback. Keep ZLS and Zig on the same major and minor version.
- **C/C++** uses `/opt/homebrew/opt/llvm/bin/clangd` on macOS and `clangd` on PATH on Linux. The experimental modules flag is enabled only for Homebrew LLVM.
- **Protobuf** uses the system `buf` for buf_ls because Mason's `buf-language-server` package is archived.

Everything else — formatters, language runtimes invoked by those formatters, and the search tools Telescope shells out to — must be installed on the system:

| Tool | Purpose |
|------|---------|
| `neovim` | The editor itself |
| `git` | Required by lazy.nvim and gitsigns |
| `node` | Node.js and npm for Mason's pyright, GraphQL, TypeScript, JSON and YAML servers |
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
| `cmake` | CMake and CTest for CMake projects |
| `python3` | Python runtime for debugpy and Python programs |
| `actionlint` | Checks the GitHub Actions workflow |
| `pytest` | Python tests and the workflow integration suite |
| `shellcheck` | Shell script linting |
| `sqlfluff` | SQL formatter and linter |
| `sqlite3` | SQLite queries and database browser tests |
| `curl` | HTTP requests from .http and .rest files |
| `font-jetbrains-mono-nerd-font` | A Nerd Font for icons (Homebrew cask) |

**Linux** — Install the tools in the table and put `clangd`, `clang-format`, `fd`, `lldb-dap` and `xdg-open` (from `xdg-utils`) on PATH. Ubuntu packages may expose `fdfind` and `lldb-dap-18` instead. See [the CI setup](scripts/ci-linux.sh) for the executable names and versions. On Linux, `make deps` checks for missing tools without installing packages.

**macOS** — After cloning, run `make deps` from the repository root. This installs Neovim if needed and uses Homebrew for missing commands. If Neovim is already available, preview the formula list with `nvim -l scripts/deps.lua --dry-run`. Existing executables are accepted without upgrading them. The terminal font is optional and installed separately.

```sh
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

Markdown source stays visible in Neovim with Treesitter syntax highlighting. The optional browser preview needs a browser and internet access for scripts loaded from a CDN, including Mermaid and KaTeX. Preview only documents you trust.

## Installation

Back up any existing config, then clone:

```sh
git clone https://github.com/rdrsss/nvim-cfg ~/.config/nvim
cd ~/.config/nvim
make deps
if [ "$(uname -s)" = Darwin ]; then export PATH="/opt/homebrew/opt/llvm/bin:$PATH"; fi
make provision
make health
```

`make provision` runs in the installed config directory, including a symlinked checkout. It waits for plugin installation, Treesitter parsers, Mason language servers, Prettier, eslint_d and debug adapters. Repeating it skips installed packages. A fresh install checks out the lazy.nvim revision in `lazy-lock.json`. The lockfile covers Neovim plugins. Mason and Homebrew use their current package versions.

You can also start Neovim interactively to bootstrap plugins, parsers and language servers. Run `:checkhealth config` for a combined report on executables, Mason packages, parsers and plugin revisions.

Parser and LSP installation may take a moment on the first launch. Use `:checkhealth nvim-treesitter`, `:checkhealth mason`, `:Mason`, and `:ConformInfo` to inspect setup problems.

### JavaScript and TypeScript tools

If you skipped `make provision`, run `:MasonInstall prettier eslint_d`. Install any project-specific ESLint parsers, plugins and shared configurations through the project’s package manager.

### Debug adapters

If you skipped `make provision`, run `:MasonInstall delve debugpy js-debug-adapter` once. On macOS, check the Xcode LLDB adapter with `xcrun --find lldb-dap`. On Linux, check the executable with `command -v lldb-dap`. For the locked nvim-dap version use Neovim 0.12.7 or newer.

## Testing

Run `make test-all` to check the configuration, plugins and installed language tools. Use `make test-clean` for a fresh install with your current Neovim. Use `make test-compat` to check the editor on 0.12.0 and the full suite on 0.12.7. Use `make test-updates` to try newer plugins. All three download dependencies into temporary directories. Use `make profile` to measure local startup. See the [test guide](tests/README.md) for CI behavior, isolation and prerequisites.

## Editing behavior

Supported buffers format before saving with a one-second timeout, extended to three seconds for SQL. `<leader>cf` formats manually and asynchronously. Both use an attached LSP formatter when no configured external formatter is available. This covers JavaScript and TypeScript through ts_ls and Protobuf through buf_ls.

Use `<leader>tf` to toggle automatic formatting for the current buffer. Manual formatting still works while it is disabled. Ruff, ShellCheck, SQLFluff and ESLint check applicable buffers on filetype detection, leaving insert mode and saving.

For JavaScript, TypeScript, JSX and TSX, Conform uses Prettier when it finds a Prettier config or a `prettier` field in `package.json`. It prefers a project-local executable. Without a config, formatting falls back to `ts_ls`. ESLint runs through `eslint_d` from the directory containing the nearest `eslint.config.{js,mjs,cjs,ts,mts,cts}`. Legacy `.eslintrc` files alone do not activate linting. Configure a TypeScript parser in the project for TypeScript syntax. Only open trusted projects with these tools enabled because JavaScript configuration files can execute code.

Bash Language Server provides navigation and completion for `sh` and `bash`. ShellCheck runs through nvim-lint only. Shell scripts keep their formatting on save.

For JSON, JSONC and YAML, SchemaStore supplies filename associations such as `package.json` and GitHub Actions workflows. The catalog loads when a JSON or YAML server starts. The servers may need network access to fetch schema contents. You can also specify a schema with a JSON `$schema` field or a YAML `# yaml-language-server: $schema=./schema.json` comment.

SQLFluff uses the SQL file's directory and filename for both formatting and linting. Put a `.sqlfluff` file in the project root or a subdirectory such as `db/`. For PostgreSQL, the minimal file is

```ini
[sqlfluff]
dialect = postgres
```

A nested config can override individual rules while inheriting the project dialect. For example, `db/.sqlfluff` can require lowercase keywords while files outside `db/` follow the root uppercase rule. Both the linter and formatter use this hierarchy even when Neovim starts outside the project.

Choose the dialect for your database. Missing dialect errors appear as diagnostics. The sqls language server needs separate connection settings for database-backed features.

Inlay hints start disabled. Toggle them per buffer with `<leader>th` when the attached server supports them. The language table lists explicit hint settings. Other servers, including lua_ls and rust_analyzer, can supply hints using their defaults.

Persistent undo and swap recovery are enabled. After a crash, use `:recover` to inspect unsaved changes.

Project-local config is enabled with `exrc`: Neovim can load `.nvim.lua`, `.nvimrc`, or `.exrc` from the current directory and its parents after a trust prompt. Use `:trust` to manage approval; trusted Lua config can execute code.

For C++ modules, clangd uses the compilation database at each client's project root. If `compile_commands.json` is a symlink into a build directory, its resolved directory is passed to clangd. When no root-level database exists, clangd uses its normal discovery behavior. Build with the matching LLVM toolchain for module compatibility.

### Large files

Files of 2 MiB or more open with the lightweight `bigfile` filetype and modelines disabled. This skips automatic language servers, Treesitter highlighting and context, linting, formatting, completion and Git hunk tracking. The automatic formatter, linter and Treesitter highlighter also check the size flag if the filetype changes later. Ordinary files retain swap recovery and persistent undo. The cutoff applies to file size on disk when reading a file. Smaller files keep their normal tooling.

## Structure

```
init.lua                  -- Entry point
lua/
  config/
    health.lua            -- :checkhealth config
    tools.lua             -- External commands and Mason package discovery
    project.lua           -- Project commands, terminal, environment and sessions
    http.lua              -- HTTP request parsing and curl response split
    review.lua            -- Branch comparison and restoration
    options.lua           -- Editor options (tabs, search, UI, etc.)
    keys.lua              -- Global keymaps and HTTP request shortcut
    filekeys.lua          -- Buffer shortcuts that follow filetype changes
    automds.lua           -- Autocommands
    lazy.lua              -- lazy.nvim bootstrap
  plugins/
    autopairs.lua         -- Auto-close brackets/parens/quotes
    autotag.lua           -- HTML, JSX and TSX closing tags
    breadcrumbs.lua       -- LSP symbol path in the winbar (nvim-navic)
    cmp.lua               -- Completion (nvim-cmp + LuaSnip + friendly-snippets)
    colorscheme.lua       -- Colorschemes (kanagawa, rose-pine, catppuccin, gruvbox-material)
    conform.lua           -- Formatting (clang-format, gofmt, stylua, ruff, rustfmt, sqlfluff, zigfmt, prettier)
    context.lua           -- Sticky Treesitter scope headers
    coverage.lua          -- Coverage signs and summary
    dap.lua               -- Debug adapters, breakpoints, stepping and inspection
    database.lua          -- SQL execution with vim-dadbod
    database-ui.lua       -- Database browser
    diffview.lua          -- Git history and side-by-side comparisons
    flash.lua             -- Visible text jumps
    gitsigns.lua          -- Git hunk signs and actions
    indent.lua            -- Buffer-local indentation guides (ibl)
    lint.lua              -- SQLFluff, Ruff, ShellCheck and eslint_d
    lsp.lua               -- LSP via Mason + vim.lsp.config (lua_ls, gopls, clangd, rust_analyzer, pyright, sqls, graphql, zls, ts_ls, buf_ls, taplo, neocmake, jsonls, yamlls, bashls, marksman) + inlay hints
    lualine.lua           -- Status line
    neotest.lua           -- Interactive Go and pytest tests, results and debugging
    neo-tree.lua          -- File explorer
    octo.lua              -- GitHub issues & PRs (:Octo)
    mdkite.lua            -- Live Markdown browser preview (:MdKite)
    replace.lua           -- Project search and replace with grug-far
    schemastore.lua       -- JSON and YAML schema catalog
    snacks.lua            -- Startup dashboard and notifications
    surround.lua          -- Add, replace and remove surrounding pairs
    test.lua              -- vim-test runners and quickfix output
    textobjects.lua       -- Structural selections and motions
    telescope.lua         -- Fuzzy finder (with fzf-native)
    treesitter.lua        -- Syntax highlighting
    trouble.lua           -- Persistent diagnostics panel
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

Leader key is `<Space>`. SQL execution, HTTP requests, Markdown preview and the Go coverage run shortcut follow the buffer's filetype. Changing filetype removes these mappings and their hints. Switching back restores them unless a buffer-local mapping already occupies the key.

### Dashboard and notifications

Start `nvim` without a file to see the dashboard. Its single-key actions are available only on that screen. Press `f` to find files, `n` for a new file, `r` for recent files, `p` for recent projects or `s` to restore the startup project's saved session. Use `c` for commands, `k` for keymaps and `q` to quit.

Interactive notifications appear briefly. Use `<leader>nh` to open or close notification history and `<leader>nd` to dismiss visible notifications. History lasts for the current editor session. Headless commands keep the standard message output.

### General

| Key | Action |
|-----|--------|
| `<C-h/j/k/l>` | Navigate between windows |
| `<S-h>` / `<S-l>` | Previous / next buffer |
| `<C-d>` / `<C-u>` | Half page down/up (centered) |
| `<leader>/` or `<Esc>` | Clear search highlight |
| `<leader>j` | Jump to visible text with Flash in normal, visual or operator-pending mode |
| `<leader>tc` | Toggle up to three lines of enclosing Treesitter context |
| `<leader>ti` | Toggle indentation guides for the current buffer |
| `J` / `K` (visual) | Move selected lines down/up |

Press `<leader>j` and type part of the target. Flash jumps as soon as the match is unique. For multiple matches, type the displayed label. Native `s`, `f`, `t` and visual surround `S` keep their existing behavior.

### Build, run and test

Save your edits first. Commands run asynchronously on files on disk. A failed command opens quickfix automatically. Use `:cnext` and `:cprev` to jump between recognized locations. Output without a location remains available in the list.

| Key | Action |
|-----|--------|
| `<leader>bb` | Build the project |
| `<leader>br` | Run the project |
| `<leader>bt` | Run the project test command |
| `<leader>bn` | Run the nearest test |
| `<leader>bf` | Test the current file or package |
| `<leader>bs` | Run the suite for the detected test runner |
| `<leader>bl` | Repeat the last vim-test command |
| `<leader>bc` | Send SIGTERM to the command’s process group on Unix |
| `<leader>bq` | Open the current quickfix list |

Cancelling with `<leader>bc` skips success actions such as loading a Go coverage report, even if the command handles SIGTERM and exits with status zero. Processes that ignore SIGTERM or leave the group can keep running.

Build, run and project test commands use the nearest directory containing a marker below, `.git` or `.nvim.lua`. Without a marker, files inside the working directory use that directory. Other files use their own parent directory. Neovim resolves symlinks before choosing a root. The first matching row with a command for the requested action wins.

| Marker | Build | Run | Test |
|---|---|---|---|
| `Makefile` | `make build` | `make run` | `make test` |
| `Cargo.toml` | `cargo build` | `cargo run` | `cargo test` |
| `go.mod` | `go build ./...` | `go run .` | `go test ./...` |
| `build.zig` | `zig build` | `zig build run` | `zig build test` |
| `package.json` | `npm run build` | `npm start` | `npm test` |
| `CMakeLists.txt` | `cmake --build build` | — | `ctest --test-dir build --output-on-failure` |
| `pyproject.toml` | — | — | `pytest` |

Configure a CMake build directory first. For a custom layout, put an override like this in a trusted `.nvim.lua` at the project root. Each array contains an executable followed by its arguments.

```lua
local root = vim.fs.dirname(debug.getinfo(1, "S").source:sub(2))
require("config.project").commands[root] = {
  build = { "make", "all" },
  run = { "./build/app" },
  test = { "make", "test-all" },
}
```

The nearest, file, suite and repeat actions use vim-test's runner detection. Open a test file first and have its runner on PATH. Go file tests run at package scope. The runner accepts one noninteractive command at a time and shows output when it finishes. Use a terminal for interactive programs.

### Interactive tests

Use uppercase `T` for Neotest in Go and pytest projects. Save edits first. Start in the project directory, open a test file and press `<leader>Ts` to discover tests. In the summary, use Enter to expand a node, `r` to run it, `d` to debug, `o` for output, `i` to jump to source and `?` for help.

| Key | Action |
|-----|--------|
| `<leader>Ts` | Toggle the interactive test summary |
| `<leader>Tn` / `<leader>Tf` | Run the nearest test or current test file |
| `<leader>Td` | Debug the nearest test using Delve or debugpy |
| `<leader>To` | Open output for the nearest test. If a Go failure has no output, show the file report from that run. |
| `<leader>Tj` / `<leader>Tk` | Jump to the next or previous failed test in the file |
| `<leader>Tr` | Rerun failed tests in the current file |
| `<leader>Tl` | Repeat the last Neotest run |
| `<leader>Tx` | Stop the nearest running test |

For Go, use a module with `go.mod`. For Python, install pytest in the project’s `.venv` or activated virtual environment. Without one, the adapter looks for the interpreter named by the pytest launcher, then falls back to `python3`. Neotest keeps its own results and run history. The existing `<leader>bn`, `<leader>bf`, `<leader>bs` and `<leader>bl` vim-test shortcuts still use quickfix.

### Project terminal and environment

Press `<leader>pt` to open a shell at the project root. Use `Ctrl-\ Ctrl-n` to leave terminal input, then `<leader>pt` to hide the split. Opening it again resumes the same shell. Run `exit` to end it.

Neovim disables swap, persistent undo and modelines for `.env`, `.env.*` and `*.dbout` files. Neovim checks the filename and the resolved symlink target when opening, renaming or writing a buffer. These settings stay off for the buffer after a private write. They cannot erase earlier history saved under another name. Recovery for unsaved edits in these buffers is limited.

Use `<leader>pe` to load or unload a trusted project root's `.env`. Use one literal `NAME=value` per line. Optional `export`, matching outer quotes and full-line `#` comments are supported. The parser skips shell expansion. Values apply to new project commands, Go coverage runs, new project shells and HTTP placeholders within that root. vim-test can repeat commands from other projects, so its quickfix runs skip loaded dotenv values. Use `<leader>bt` for a project test command with dotenv values. Existing shells keep their environment. Neovim's global environment and database connections stay unchanged.

**Check the root before loading secrets.** Two folders without project markers beneath the same working directory can share a root. Inspect it with `:lua print(require("config.project").root())`. Use separate working directories or project markers to keep their environments separate.

### HTTP requests

In a `.http` or `.rest` file, place the cursor in a request and press `<leader>ar`. Separate requests with `###` and put a blank line before a body. The second example needs `TOKEN` loaded with `<leader>pe`.

```http
GET http://127.0.0.1:8080/status
###
POST http://127.0.0.1:8080/items
Authorization: Bearer {{TOKEN}}
Content-Type: application/json

{"name":"example"}
```

Review the destination before sending. The client passes expanded values to curl over stdin. The response split shows headers and body, which may contain sensitive data. Press `<leader>ac` there to cancel or close.

### SQL execution

Press `<leader>sb` to toggle the database browser. Use `:DBUIAddConnection` to add a connection, or set one for a standalone SQL buffer with `:let b:db = 'sqlite:/absolute/path/to/demo.db'`. Other engines need their own command-line clients, such as `psql` for PostgreSQL.

The database browser stores saved connection URLs as plain text under Neovim’s data directory in `db_ui/connections.json`. The directory is restricted to your user. Keep passwords out of URLs and use your database client’s credential store.

**Check the active database before executing writes.** In normal mode `<leader>sq` runs the entire SQL buffer. In visual mode it runs whole selected lines, including any other statements on those lines. Saving alone never triggers query execution.

### Test coverage

In a Go buffer, press `<leader>vr` to run `go test -coverprofile=coverage.out ./...` from the nearest module root. This replaces that module’s `coverage.out` and refreshes coverage signs on success. Report paths resolve against the module root so a matching filename in another module does not receive its signs. Open the source files you want to inspect before running. The project runner sends failures to quickfix and supports cancellation with `<leader>bc`.

For other languages, generate the report separately and start Neovim in the project root. Press `<leader>vl` to load the report, `<leader>vt` to toggle signs, `<leader>vs` for a summary or `<leader>vc` to clear signs. Use `:CoverageLoadLcov path/to/lcov.info` for an explicit LCOV file.

### Project navigation

| Key | Action |
|-----|--------|
| `<leader>pp` | Pick a recent project, then find a file in it |
| `<leader>pf` | Find files under the current project root |
| `<leader>pg` | Search text under the current project root |

Recent projects come from the current root, open files and Neovim’s recent file list. The picker skips missing files and folders without project markers. These searches keep the editor’s working directory unchanged. Use `<leader>ff` and `<leader>fg` for searches from the working directory.

### Project sessions

`<leader>ps` saves the current editor layout, including listed buffers, splits and tabs, under the detected project root's key in Neovim's state directory. Saving again replaces that snapshot. Session files do not store unsaved text. From the same project, press `<leader>pr` to restore it. Restoration stops for unsaved edits. Running terminal jobs can stay open.

### Structural editing

Typing `>` on an opening tag in HTML, JSX or TSX inserts the matching closing tag. Self-closing tags stay as typed. Tag names remain independent when editing existing markup.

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

### Debugging

Press `<leader>Db` on an executable line, then `<leader>Dc` to launch. Use uppercase `D` for debugging. Lowercase `<leader>d` still shows the diagnostic under the cursor.

| Key | Action |
|-----|--------|
| `<leader>Db` | Toggle a breakpoint |
| `<leader>DB` | Set a conditional breakpoint |
| `<leader>Dl` | List breakpoints in quickfix |
| `<leader>DC` | Run to the cursor while paused |
| `<leader>Dc` | Start or continue |
| `<leader>Do` / `<leader>Di` / `<leader>Du` | Step over / into / out |
| `<leader>Dh` | Inspect the value under the cursor |
| `<leader>Ds` / `<leader>Df` | Show variables / call stack |
| `<leader>Dr` | Toggle the debug REPL |
| `<leader>Dt` | Terminate the session |

- **C, C++, Rust and Zig** use LLDB. Build with debug symbols and select the executable when prompted.
- **Go** uses Delve. Choose the current package or its tests.
- **Python** uses debugpy. It runs the current file with the project’s `.venv/bin/python` when present, otherwise `python3` on PATH.
- **JavaScript and TypeScript** run the current file with Node. TypeScript requires a Node version that supports the syntax used by your file. Browser and bundler projects need their own launch configuration.

### Diagnostics

The Trouble panel updates while you edit and stays open when the last issue clears. Toggle it closed before switching between workspace and buffer views.

| Key | Action |
|-----|--------|
| `<leader>xx` | Toggle workspace diagnostics panel |
| `<leader>xb` | Toggle current buffer diagnostics panel |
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
| `<leader>fc` | Search user and plugin commands |
| `<leader>fk` | Search global and buffer-local mappings |
| `<leader>ff` | Find files |
| `<leader>fg` | Live grep |
| `<leader>fw` | Search word under cursor |
| `<leader>fb` | Buffers |
| `<leader>fo` | Recent files |
| `<leader>fs` | Document symbols (LSP) |
| `<leader>fS` | Search workspace symbols as you type (LSP) |
| `<leader>fd` | Workspace diagnostics |
| `<leader>fr` | Resume last search |
| `<leader>fh` | Help tags |

### Project search and replace

Save pending edits first. Press `<leader>fR` (uppercase R) to open grug-far. The Paths field starts at the nearest project marker used by the build commands and falls back to the editor's working directory. Check this field before applying changes. Lowercase `<leader>fr` still resumes Telescope.

Use Tab to move between the search and replacement fields. Ripgrep previews matches as you type. Press Escape to use the panel's normal-mode actions.

| Key | Action |
|-----|--------|
| `<leader>Ri` | Preview the selected location |
| `<leader>Rq` | Send results to quickfix |
| `<leader>Rr` | Apply the replacement to matching files on disk |
| `<leader>Rc` | Close the panel |
| `g?` | Show all panel actions |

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

### Code intelligence

Workspace search, call hierarchy and CodeLens shortcuts appear in which-key when an attached server supports them. The winbar shows the filename and up to four levels of enclosing symbols from nvim-navic. Treesitter context remains independently toggleable with `<leader>tc`.

| Key | Action |
|-----|--------|
| `<leader>ci` | List callers of the symbol under the cursor in quickfix |
| `<leader>co` | List calls made by that symbol in quickfix |
| `<leader>tl` | Toggle CodeLens annotations for this buffer |
| `<leader>cl` | Run a CodeLens action on the current line |
| `zc` / `zo` | Close / open the fold at the cursor |
| `za` | Toggle the fold at the cursor |
| `zM` / `zR` | Close / open all folds |

Folds start open. Neovim uses the server's folding ranges in ordinary windows that use manual folding. Diff views keep their own folding. Indent guides are on by default and skip large files and utility panels.

CodeLens starts off. Servers decide which annotations and actions are available. For example, gopls can offer a generate action above a Go directive. Review the directive before running it. Toggling annotations alone runs no commands.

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

### Git history and side-by-side diffs

| Key | Action |
|-----|--------|
| `<leader>gd` | Compare working changes and staged files in Diffview |
| `<leader>gf` | Browse the current file’s history |
| `<leader>gl` | Browse repository history |
| `<leader>gc` | Close the diff or history tab |

Use `:DiffviewOpen origin/main...HEAD` to compare committed changes from a merge-base. Substitute the target ref for your repository. Select a range visually and run `:DiffviewFileHistory` for line history.

### GitHub (octo.nvim)

| Key | Action |
|-----|--------|
| `<leader>go` | Octo menu |
| `<leader>gi` | List issues |
| `<leader>gp` | List PRs |
| `<leader>gr` | Start PR review |
| `<leader>gS` | Search issues/PRs |

### Markdown browser preview

| Key in Markdown | Action |
|-----|--------|
| `<leader>mp` | Start the live browser preview or stop its server |
| `<leader>mr` | Refresh the preview from the current buffer |

Marksman checks links and provides navigation in the source buffer. Use `gd` on a Markdown link to follow it.

Run `:MdKite start` to open the preview in your default browser. Edits refresh automatically. Use `:MdKite stop` to stop serving. Each Neovim process uses its own loopback port and temporary workspace. Raw HTML is disabled.

### Completion (insert mode)

LuaSnip loads friendly-snippets on demand. For example, type `req` in Lua and select the require snippet. Use Tab and Shift-Tab to move between placeholders when the menu is closed.

| Key | Action |
|-----|--------|
| `<C-Space>` | Trigger completion |
| `<CR>` | Confirm selection |
| `<Tab>` / `<S-Tab>` | Next / previous item |

## Language Support

| Language | LSP | Formatter | Treesitter | Configured Inlay Hints |
|----------|-----|-----------|------------|-------------|
| C/C++ | clangd | clang-format | yes | yes |
| Go | gopls | gofmt | yes | yes |
| Lua | lua_ls | stylua | yes | -- |
| Rust | rust_analyzer | rustfmt | yes | -- |
| SQL | sqls | sqlfluff | yes | -- |
| Python | pyright | ruff | yes | -- |
| Zig | zls | zigfmt (`zig fmt`) | yes | -- |
| GraphQL | graphql | -- | yes | -- |
| JS/TS (including JSX/TSX) | ts_ls | Prettier with project config, ts_ls fallback | yes | yes |
| Protobuf | buf_ls (system `buf`) | buf_ls (fallback) | yes | -- |
| HTML/CSS | -- | -- | yes | -- |
| Bash / sh | bashls | -- | yes | -- |
| JSON / JSONC | jsonls | jsonls (fallback) | yes | -- |
| YAML | yamlls | yamlls (fallback) | yes | -- |
| TOML | taplo | taplo (fallback) | yes | -- |
| CMake | neocmake | LSP when available | yes | -- |
| Markdown | marksman | -- | yes | -- |

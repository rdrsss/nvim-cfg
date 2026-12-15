# Testing the Neovim configuration

Run `make test-all` from the repository root to run every group even if one fails. Each target returns a nonzero status on failure. The pre-fix results at the end of this guide give a historical comparison.

| Command | Scope |
| --- | --- |
| `make check` | Parse the Lua files, validate lockfile entries and run StyLua, ShellCheck and actionlint |
| `make test` | Start the editor, check installed plugin revisions, exercise mappings, snippets, tab focus, highlighting, Git hunks and themes |
| `make test-integration` | Run external formatters, SQLFluff and language servers against temporary projects, then exercise editing, branch review, project workflows, panels, debugging, navigation, large files, code intelligence, developer tools and interactive startup |
| `make audit` | Check review preferences, API usage, reloading, recovery, mappings, documentation, sensitive buffers, project isolation and filetype changes |
| `make health` | Run the reliability group, including the same checks as `:checkhealth config` |
| `make profile` | Measure five headless starts and show the slowest plugin loads |
| `make test-clean` | Bootstrap an empty Neovim installation, verify the original lockfile, run the suite and profile |
| `make test-compat` | Verify official Linux x86-64 or Apple Silicon downloads, provision on 0.12.7, run editor checks on 0.12.0, then run the full suite and profile on 0.12.7 |
| `make test-updates` | Try plugin updates in a disposable installation and test the resulting lockfile |
| `sh tests/run.sh sql` | Run one group. Valid names are `editor`, `format`, `sql`, `servers`, `languages`, `editing`, `review`, `workflows`, `tools`, `debug`, `navigation`, `large`, `intelligence`, `developer`, `experience`, `interactive`, `isolation`, `audit`, `keymaps`, `hardening`, `transitions` and `reliability` |

Use the [normal installation](../README.md#installation) first. The runner uses Neovim, Git, the existing plugin checkouts, compiled parsers and Mason tools. Integration checks also require the system tools listed in the README. Missing tools fail their checks. No additional test framework is required.

The interactive suite checks Go failure output with real test runs. It also simulates an empty per-test report to verify that Neotest uses the file report from the same run.

## Continuous integration and updates

The [Neovim workflow](../.github/workflows/neovim.yml) has read-only repository access.

| Trigger | Ubuntu 24.04 x86-64 | macOS 15 |
| --- | --- | --- |
| Push or pull request | `make check`, `make test-clean`, `make test-compat` | — |
| Monday at 09:17 UTC | `make test-updates` | `make test-clean` |
| Manual | Same as push, or choose `updates` to test upstream revisions | Select `macos` for a locked install |

The Linux jobs use [pinned binaries](../scripts/ci-linux.sh) including Neovim 0.13.0. The integration jobs also use Node 24, Go, the runner's Rust toolchain, Ubuntu LLVM and a private Python environment. The macOS job checks the Homebrew LLVM path and Xcode debugger.

The compatibility job verifies the SHA-256 digest of each release archive before extraction. It shares the disposable plugins, parsers and Mason tools between the two editors. The older editor runs only `make test` because the locked nvim-dap requires 0.12.7. Updating a minimum version requires updating its release digest in `scripts/fetch-nvim.sh`.

All three network targets copy the config, lockfile and tests into temporary XDG directories. Check the [platform dependencies](../README.md#system-dependencies) and run `make deps`. System tools, HOME and language package caches are shared. Plugins and tool installers run with your user permissions, so only run these targets on code you trust.

The update check first verifies a locked install, runs lazy.nvim's update in the copy, prints the lockfile diff, then rebuilds parsers and tests the candidate versions. It deletes the temporary copy on exit. To adopt a passing update, apply the selected revisions locally and run `make test-all` again before committing. Upstream branches may have moved since the check.

`make profile` uses the same isolated startup as the local tests. It reports the median of five headless starts and inclusive lazy.nvim timings from the fifth run. These include dependencies and can overlap. Five separate processes measure opening a 200-line Markdown fixture and loading its preview plugins. These measurements exclude browser launch and rendering. Compare runs on the same machine. Use `:Lazy profile` for interactive startup.

## Isolation

The editor group exercises the real Markdown preview server on loopback, intercepts the browser launch and fetches the page with curl. It checks the updated Markdown source in the temporary workspace. The test does not run browser scripts.

The `keymaps` group compares plugin declarations and direct mappings (including simulated LSP capabilities) against which-key groups and README leader shortcuts. The `hardening` group checks private buffers, symlink targets on read and write, database storage, missing tools and two projects with concurrent terminals. Its missing curl, command and shell messages are expected.

The `transitions` group changes a buffer's filetype before and after loading the SQL, Markdown and Go coverage plugins. It checks mapping removal, restoration and user overrides. Stale SQL and HTTP callbacks run against test doubles. The tests inspect stale mappings directly because replaying a recursive mapping could hang the suite.

The `isolation` group covers sensitive renames and writes, sibling projects and symlinks, pytest replay, shell child cancellation and duplicate Go filenames. A shell fixture traps SIGTERM and exits successfully to verify that cancellation still suppresses the success callback. The `intelligence` group checks mapping cleanup after the last gopls client detaches and preserves a user override.

The `interactive` group uses disposable Go and pytest projects. It checks discovery, runs a passing test, repeats it from another location, runs the file, inspects a failure and repairs it. A marker confirms that a failed-only rerun skips the passing test. Both adapters must stop at a breakpoint and resume. The Go coverage check starts outside the module and verifies report placement and signs.

The `experience` group launches interactive Neovim processes on private pseudo-terminals. It checks startup with and without a filename, dashboard actions, notification history, session restoration, Telescope command and keymap search, and project navigation with unsaved edits.

The `developer` group uses a temporary home and project to exercise environment loading, shell reuse, HTTP requests to a loopback server, SQLite queries and browsing, and Go coverage. It clears inherited database settings and reuses the Go build cache.

Each group starts a fresh headless Neovim process in a temporary working directory. The runner keeps the Go build cache from before XDG isolation so Linux can reuse the standard library compiled during provisioning. It copies the working tree configuration, redirects Neovim state and cache, disables ShaDa, and links to installed dependencies. It suppresses lazy.nvim installs and updates, Mason registry refresh, and parser downloads. The parser test checks both the requested installation list and actual parsing. The bootstrap test runs a separate process with a failing Git stub.

The server group starts real clients one at a time in a temporary Git repository. It checks initialization, mappings, clangd launch arguments, Markdown link navigation and diagnostics, ShellCheck diagnostics, and TypeScript and Protobuf formatting after the servers are ready. The formatting readiness probe retries a timeout once with a 20-second budget after the initial eight seconds. Other errors fail immediately. The actual save uses the normal editor timeout and runs once. The sqls fixture uses in-memory SQLite. No external database or GitHub account is required. Other groups start with the configured language servers disabled to keep LSP fallback from masking formatter failures.

The languages group runs Prettier and eslint_d in a temporary home, checks nested project configs, and verifies that lint diagnostics respond to unsaved edits. It keeps SchemaStore’s filename associations for `package.json` and GitHub Actions workflows and substitutes a local schema to test both language servers without downloading schemas.

The editing group checks structural motions, surround editing, per-buffer formatting, unsaved Python and shell diagnostics, and location and quickfix lists. The review group creates a disposable Git repository with diverging branches and checks the tree, hunk bases, and exit behavior.

The workflows group needs Make, Go and pytest. Its temporary Makefile, Python test and Go test deliberately fail to verify quickfix navigation. The expected command failures appear alongside the passing assertions. The group also checks command overrides, cancellation, session restore and Lua snippets.

The tools group exercises Trouble with synthetic diagnostics. The review group also checks Diffview against the disposable repository. The debug group launches temporary programs through LLDB, Delve, debugpy and the Node debug adapter. It needs the [debug adapters](../README.md#debug-adapters), a Node version with native TypeScript support, Python 3 and local C, C++, Rust, Zig and Go toolchains. Each program must stop on the requested line and resume. Python also exercises step-over and run to cursor. The group checks conditional breakpoints and the breakpoint list.

The navigation group jumps with Flash, verifies a visible context header and types HTML, JSX and TSX tags. It also previews and applies replacements in a temporary project, checking that an identical match outside the project stays unchanged. The `large` group checks the 2 MiB boundary, modelines, explicit filetype changes, recovery settings and normal behavior in the next buffer. The `servers` group verifies that Pyright skips a large Python file with a filetype modeline.

The intelligence group starts gopls in a temporary two-file module. It checks real fold ranges, winbar text, indent guides, both call directions, workspace search and client detachment. The CodeLens test retrieves an action from gopls and intercepts execution before it can run the generator. The servers group compares available shortcuts against each server's capabilities.

## Reading results

- `FAIL` identifies a failed expectation. `ERROR` indicates a group could not finish. The runner continues with the remaining groups.
- SQL tests use a PostgreSQL dialect and an extra space in `select  1;`. They check the SQLFluff diagnostic code LT01, the saved file and diagnostic refresh separately. A second fixture combines a root dialect and uppercase keyword rule with a lowercase override under `db/`. It checks CP01 and LT01, then verifies the saved text and cleared diagnostics inside and outside that subtree. The SQL group uses a temporary home directory to avoid a personal default dialect.
- A controlled SQL formatter sleeps for 650 ms to catch regressions to the old 500 ms limit. The current save timeout is three seconds for SQL and one second for other filetypes.
- Activation, lazy loading, mapping choices and swap recovery reflect review recommendations. Revisit those expectations if you choose a different policy. Documentation checks look for specific stale wording and need review when the tables change.
- Coverage follows the review findings. The local suite skips fresh network installs. Coverage excludes authenticated GitHub operations and visual terminal rendering. Test counts describe expectations, not line coverage.

## Historical baseline before the initial fixes

Baseline on Neovim 0.13.0 with all 29 installed plugin revisions matching the working lockfile. Counts describe individual expectations. Some findings have several tests.

| Group | Passed | Failed | Failures |
| --- | ---: | ---: | --- |
| Editor | 51 | 12 | Git error reporting, two lazy commands, format prefix, Mason activation, tab focus, eager lint and themes, two snippet keys, TSX install and highlighting |
| Format | 8 | 1 | Controlled slow save |
| SQL | 9 | 5 | Read and save diagnostics from outside the project or with nested config, silent missing dialect |
| Servers | 15 | 3 | Zig 0.17.1 with ZLS 0.16.0, references prefix, unsupported hint toggle |
| Audit | 0 | 11 | Swap recovery, hidden parser errors, legacy Conform options, duplicate hint declarations, three reload checks and four documentation checks |

The separate syntax and lockfile check passed. StyLua flagged the existing mapping layout in `lua/plugins/render-markdown.lua`. Real formatter timings may vary, particularly during cold starts.

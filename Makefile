.PHONY: test check test-integration test-all

test:
	sh tests/run.sh editor

check:
	nvim --headless -u NONE -i NONE -l tests/check.lua
	stylua --check init.lua lua colors tests scripts
	shellcheck tests/*.sh scripts/*.sh
	actionlint .github/workflows/neovim.yml

test-integration:
	sh tests/run.sh format sql servers languages editing review workflows tools debug navigation large intelligence developer experience interactive isolation

test-all:
	$(MAKE) -k check test test-integration audit health

.PHONY: audit
audit:
	sh tests/run.sh audit keymaps hardening transitions

.PHONY: deps provision health profile test-clean test-compat test-updates
ifeq ($(shell uname -s),Darwin)
deps: export PATH := /opt/homebrew/opt/llvm/bin:$(PATH)
endif

deps:
	@if ! command -v nvim >/dev/null; then test "$$(uname -s)" = Darwin && brew install neovim || exit 1; fi
	nvim -l scripts/deps.lua

provision:
	@test "$$(pwd -P)" = "$$(echo 'io.write(vim.uv.fs_realpath(vim.fn.stdpath("config")) or "")' | nvim --headless -u NONE -i NONE -l /dev/stdin)" || { echo "Run from the installed Neovim config"; exit 1; }
	nvim --headless -i NONE '+luafile scripts/provision.lua' '+cquit 2'

health:
	sh tests/run.sh reliability

profile:
	sh tests/run.sh profile

test-clean:
	sh tests/clean.sh locked

test-compat:
	sh tests/clean.sh compat

test-updates:
	sh tests/clean.sh updates

.PHONY: test check test-integration test-all

test:
	sh tests/run.sh editor

check:
	nvim --headless -u NONE -i NONE -l tests/check.lua
	stylua --check init.lua lua colors tests

test-integration:
	sh tests/run.sh format sql servers editing review workflows tools debug

test-all:
	$(MAKE) -k check test test-integration audit

.PHONY: audit
audit:
	sh tests/run.sh audit

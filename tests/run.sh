#!/bin/sh
set -eu
TEST_ROOT=$(pwd -P)
export TEST_ROOT
data=$(nvim --headless -u NONE -i NONE -l /dev/stdin <<'LUA'
io.write(vim.fn.stdpath("data"))
LUA
)
if [ ! -f "$data/lazy/lazy.nvim/lua/lazy/init.lua" ]; then
  echo "Missing lazy.nvim in $data/lazy. Install the configuration first." >&2
  exit 1
fi
tmp=$(mktemp -d)
tmp=$(cd "$tmp" && pwd -P)
trap 'rm -rf "$tmp"' EXIT
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
# Fixture builds are independent projects. Recursive GNU Make adds directory
# messages to their quickfix output when it inherits the outer build's flags.
unset MAKELEVEL MAKEFLAGS MFLAGS GNUMAKEFLAGS MAKEFILES
unset NVIM_APPNAME VIMINIT EXINIT
# Linux Go derives GOCACHE from XDG_CACHE_HOME. Keep the build cache used
# during provisioning so the first Go test can reuse the standard library.
if command -v go >/dev/null; then
  GOCACHE=$(go env GOCACHE)
  export GOCACHE
fi
export XDG_CONFIG_HOME="$tmp/config" XDG_DATA_HOME="$tmp/data" XDG_CACHE_HOME="$tmp/cache" XDG_STATE_HOME="$tmp/state"
mkdir -p "$tmp/config/nvim" "$tmp/data/nvim/mason"
cp -R init.lua colors lua lazy-lock.json "$tmp/config/nvim/"
for dir in lazy site mason/bin mason/packages mason/registries; do
  if [ -d "$data/$dir" ]; then
    ln -s "$data/$dir" "$tmp/data/nvim/$dir"
  fi
done
status=0
for suite do
  echo "=== $suite ==="
  mkdir "$tmp/$suite"
  (cd "$tmp/$suite" || exit 1
   if [ "$suite" = developer ]; then
     unset DATABASE_URL DBUI_URL DBUI_NAME NVIM_FIXTURE
     export NO_PROXY=127.0.0.1 no_proxy=127.0.0.1
     export HOME="$tmp/developer"
   fi
   if [ "$suite" = interactive ] || [ "$suite" = isolation ]; then
     unset VIRTUAL_ENV PYTEST_ADDOPTS PYTHONPATH
   fi
   if [ "$suite" = languages ]; then
     unset ESLINT_D_ROOT ESLINT_D_MISS ESLINT_USE_FLAT_CONFIG
     export HOME="$tmp/languages"
   fi
   if [ "$suite" = sql ]; then export HOME="$tmp/sql"; fi
   if [ "$suite" = profile ]; then
     for run in 1 2 3 4 5; do
       PROFILE_RUN=$run nvim --headless -i NONE -u "$TEST_ROOT/tests/init.lua" --startuptime "$tmp/time" \
         "+lua dofile(vim.env.TEST_ROOT .. '/tests/profile.lua')" '+cquit 2' || exit 1
     done
     awk '/NVIM STARTED/ {print $1}' "$tmp/time" | sort -n > "$tmp/runs"
     test "$(wc -l < "$tmp/runs")" -eq 5 || exit 1
     echo "Median headless startup (5 runs): $(sed -n '3p' "$tmp/runs") ms"
     for run in 1 2 3 4 5; do
       PROFILE_RUN=markdown nvim --headless -i NONE -u "$TEST_ROOT/tests/init.lua" \
         "+lua dofile(vim.env.TEST_ROOT .. '/tests/profile.lua')" '+cquit 2' || exit 1
     done
     for metric in open preview; do
       test "$(wc -l < "$metric.times")" -eq 5 || exit 1
       sort -n "$metric.times" | awk -v name="$metric" 'NR == 3 {printf "Median Markdown %s (5 runs): %.3f ms\n", (name == "preview" ? "preview plugin load" : name), $1/1000000}'
     done
     exit
   fi
   TEST_SUITE=$suite nvim --headless -i NONE -u "$TEST_ROOT/tests/init.lua" \
    '+lua dofile(vim.env.TEST_ROOT .. "/tests/run.lua")' '+cquit 2') || status=1
done
exit "$status"

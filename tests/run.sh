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
unset NVIM_APPNAME VIMINIT EXINIT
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
   if [ "$suite" = sql ]; then export HOME="$tmp/sql"; fi
   TEST_SUITE=$suite nvim --headless -i NONE -u "$TEST_ROOT/tests/init.lua" \
    '+lua dofile(vim.env.TEST_ROOT .. "/tests/run.lua")' '+cquit 2') || status=1
done
exit "$status"

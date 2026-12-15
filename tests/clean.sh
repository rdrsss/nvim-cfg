#!/bin/sh
set -eu
tmp=$(mktemp -d)
tmp=$(cd "$tmp" && pwd -P)
trap 'rm -rf "$tmp"' EXIT
unset NVIM_APPNAME VIMINIT EXINIT
export XDG_CONFIG_HOME="$tmp/config" XDG_DATA_HOME="$tmp/data" XDG_CACHE_HOME="$tmp/cache" XDG_STATE_HOME="$tmp/state"
export GIT_TERMINAL_PROMPT=0
dest="$tmp/config/nvim"
mkdir -p "$dest"
cp -R .github init.lua lua colors lazy-lock.json tests scripts Makefile .stylua.toml docs README.md "$dest/"
cp lazy-lock.json "$tmp/original"
cd "$dest"

if [ "$1" = compat ]; then
  sh scripts/fetch-nvim.sh 0.12.0 "$tmp/0.12.0"
  sh scripts/fetch-nvim.sh 0.12.7 "$tmp/0.12.7"
  export PATH="$tmp/0.12.7/bin:$PATH"
fi
make provision
diff -u "$tmp/original" lazy-lock.json
if [ "$1" = compat ]; then
  echo "Editor tests on Neovim 0.12.0"
  PATH="$tmp/0.12.0/bin:$PATH" make test
  echo "Full suite on Neovim 0.12.7"
fi
if [ "$1" = updates ]; then
  NVIM_UPDATE_SANDBOX="$tmp" nvim --headless -i NONE '+luafile tests/update.lua' '+cquit 2'
  diff -u "$tmp/original" lazy-lock.json || test "$?" = 1
  # Rebuild parsers from the new Treesitter revision on restart.
  mv "$tmp/data/nvim/site" "$tmp/previous-site"
  make provision
fi
make test-all
make profile

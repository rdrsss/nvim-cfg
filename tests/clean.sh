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

# Use the official Apple Silicon builds without replacing the installed editor.
fetch_nvim() {
  version=$1
  checksum=$2
  mkdir "$tmp/$version"
  curl -fsSL --retry 3 "https://github.com/neovim/neovim/releases/download/v$version/nvim-macos-arm64.tar.gz" -o "$tmp/nvim.tar.gz"
  echo "$checksum  $tmp/nvim.tar.gz" | shasum -a 256 -c -
  tar -xzf "$tmp/nvim.tar.gz" -C "$tmp/$version"
  test "$("$tmp/$version/nvim-macos-arm64/bin/nvim" --version | head -n 1)" = "NVIM v$version"
}

if [ "$1" = compat ]; then
  fetch_nvim 0.12.0 cf0137d6961785c34926f879b7a5b5fa0371ab0d6e2959e390e2f00b46165ce9
  fetch_nvim 0.12.7 465d836c7a5bf950f026c4f2debc4764f5699a26e56f431da098bcbbfeab2c70
  export PATH="$tmp/0.12.7/nvim-macos-arm64/bin:$PATH"
fi
make provision
diff -u "$tmp/original" lazy-lock.json
if [ "$1" = compat ]; then
  echo "Editor tests on Neovim 0.12.0"
  PATH="$tmp/0.12.0/nvim-macos-arm64/bin:$PATH" make test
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

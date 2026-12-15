#!/bin/sh
# Extract a verified release into a private directory, leaving the host editor alone.
set -eu
version=$1
dest=$2
case "$(uname -s)-$(uname -m)" in
  Darwin-arm64) archive=nvim-macos-arm64 ;;
  Linux-x86_64) archive=nvim-linux-x86_64 ;;
  *) echo "Unsupported Neovim release platform" >&2; exit 1 ;;
esac
case "$archive/$version" in
  nvim-macos-arm64/0.12.0) sha=cf0137d6961785c34926f879b7a5b5fa0371ab0d6e2959e390e2f00b46165ce9 ;;
  nvim-macos-arm64/0.12.7) sha=465d836c7a5bf950f026c4f2debc4764f5699a26e56f431da098bcbbfeab2c70 ;;
  nvim-linux-x86_64/0.12.0) sha=160b69125defb16e60b283b69be112fd4850d67ac8f9a752328c20ad43ec34af ;;
  nvim-linux-x86_64/0.12.7) sha=bb488a65a18b75c4bf35f128ac91b962eab845ba0e89685f33609b70f6090a12 ;;
  nvim-linux-x86_64/0.13.0) sha=c5729f72f4e1928b5a986237f6b9e0751471724734389c3d6110dab857a805a0 ;;
  *) echo "No checksum for $archive $version" >&2; exit 1 ;;
esac
mkdir "$dest"
cd "$dest"
curl -fsSL --retry 3 "https://github.com/neovim/neovim/releases/download/v$version/$archive.tar.gz" -o nvim.tar.gz
if command -v sha256sum >/dev/null; then
  echo "$sha  nvim.tar.gz" | sha256sum -c -
else
  echo "$sha  nvim.tar.gz" | shasum -a 256 -c -
fi
tar -xzf nvim.tar.gz --strip-components=1
test "$(bin/nvim --version | head -n 1)" = "NVIM v$version"

#!/bin/sh
# GitHub's Ubuntu x86-64 image supplies compilers, Rust and GitHub CLI.
set -eu
root=${RUNNER_TEMP:?}/nvim-tools
bin=$root/bin
mkdir -p "$bin"
sh scripts/fetch-nvim.sh 0.13.0 "$root/editor"
printf '%s\n' "$root/editor/bin" "$bin" >> "${GITHUB_PATH:?}"
cd "$root"
fetch() {
  curl -fsSL --retry 3 "$1" -o download
  echo "$2  download" | sha256sum -c -
}
fetch https://github.com/JohnnyMorganz/StyLua/releases/download/v2.7.0/stylua-linux-x86_64.zip \
  0614b17b21f02f8ac6f39723c5a2f1920c3421ecefa4e5a79e0e7a871d821849
unzip -q download -d bin
fetch https://github.com/rhysd/actionlint/releases/download/v1.7.12/actionlint_1.7.12_linux_amd64.tar.gz \
  8aca8db96f1b94770f1b0d72b6dddcb1ebb8123cb3712530b08cc387b349a3d8
tar -xzf download -C bin actionlint
if [ "$1" = check ]; then exit 0; fi

fetch https://github.com/tree-sitter/tree-sitter/releases/download/v0.27.3/tree-sitter-linux-x64.gz \
  7e2749220beb2aa6cfdde777b71539bd6dfbbcaf6ad5ecf5c2fe19eeeabb2c6e
gzip -dc download > bin/tree-sitter
fetch https://github.com/bufbuild/buf/releases/download/v1.76.0/buf-Linux-x86_64 \
  a5207dc47826c273d84ce310b803e802c44d5de7d00e999ab3f240905696a0b8
install -m 755 download bin/buf
chmod +x bin/tree-sitter
fetch https://ziglang.org/download/0.17.1/zig-x86_64-linux-0.17.1.tar.xz \
  3581863e3cbcfd0fce0efc682ce7e9e93da96668a977791d356a26d2a7e9b17a
tar -xJf download
ln -s "$root/zig-x86_64-linux-0.17.1/zig" bin/zig
fetch https://github.com/zigtools/zls/releases/download/0.17.0/zls-x86_64-linux.tar.xz \
  dfa4514e1868803fdf2ae56832c88b9d400094d70ea6bb136b57bcc91af10258
tar -xJf download -C bin zls
ln -s /usr/bin/fdfind bin/fd
ln -s /usr/bin/lldb-dap-18 bin/lldb-dap
python3 -m venv python
python/bin/pip install --disable-pip-version-check pytest ruff sqlfluff
for cmd in pytest ruff sqlfluff; do
  ln -s "$root/python/bin/$cmd" "bin/$cmd"
done

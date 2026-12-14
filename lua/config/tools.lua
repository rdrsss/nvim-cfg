local M = {}
-- Formula names for system commands used by the editor and test suite.
M.formula = {
  sqlite3 = "sqlite",
  rg = "ripgrep",
  ["tree-sitter"] = "tree-sitter-cli",
  ["clang-format"] = "llvm",
  python3 = "python",
  npm = "node",
  gofmt = "go",
  rustc = "rust",
  rustfmt = "rust",
  cargo = "rust",
}
M.commands = {
  "git",
  "curl",
  "sqlite3",
  "node",
  "npm",
  "tree-sitter",
  "gh",
  "rg",
  "fd",
  "clang-format",
  "go",
  "gofmt",
  "rustc",
  "rustfmt",
  "cargo",
  "zig",
  "zls",
  "buf",
  "stylua",
  "ruff",
  "cmake",
  "python3",
  "pytest",
  "shellcheck",
  "sqlfluff",
  "actionlint",
}

function M.packages()
  local packages = { "debugpy", "delve", "js-debug-adapter", "prettier", "eslint_d" }
  local mapping = require("mason-lspconfig.mappings").get_mason_map().lspconfig_to_package
  for _, server in ipairs(require("mason-lspconfig.settings").current.ensure_installed) do
    local package_name = assert(mapping[server], "No Mason package for " .. server)
    table.insert(packages, package_name)
  end
  return packages
end

function M.missing(packages)
  return vim.tbl_filter(function(name)
    return not require("mason-registry").is_installed(name)
  end, packages)
end

return M

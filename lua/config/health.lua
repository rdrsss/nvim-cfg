local M = {}

function M.problems()
  local errors = {}
  local function check(ok, message)
    if not ok then
      table.insert(errors, message)
    end
  end

  check(vim.fn.has("nvim-0.12.7") == 1, "Use Neovim >= 0.12.7 for nvim-dap")
  local tools = require("config.tools")
  for _, cmd in ipairs(tools.commands) do
    check(vim.fn.executable(cmd) == 1, "Missing " .. cmd .. " — run make deps and check PATH")
  end
  check(vim.fn.executable(tools.clangd) == 1, "Missing " .. tools.clangd .. " — install LLVM")
  if tools.lldb.command == "xcrun" and vim.fn.executable("xcrun") == 1 then
    check(vim.system({ "xcrun", "--find", "lldb-dap" }):wait(5000).code == 0, "Install Xcode with lldb-dap")
  else
    check(vim.fn.executable(tools.lldb.command) == 1, "Missing debug launcher " .. tools.lldb.command)
  end

  for _, cmd in ipairs({ "debugpy-adapter", "js-debug-adapter", "dlv" }) do
    check(vim.fn.executable(cmd) == 1, "Missing " .. cmd .. " — run make provision")
  end
  local ok, packages = pcall(tools.packages)
  if ok then
    for _, name in ipairs(tools.missing(packages)) do
      table.insert(errors, "Missing Mason package " .. name .. " — run make provision")
    end
  else
    table.insert(errors, "Check the Mason registry with :MasonUpdate — " .. tostring(packages))
  end
  check(tools.parsers, "Treesitter failed to initialize — check :Lazy")
  for _, lang in ipairs(tools.parsers or {}) do
    local loaded, parser = pcall(vim.treesitter.language.add, lang)
    check(loaded and parser, "Missing or incompatible parser " .. lang .. " — run :TSInstall " .. lang)
  end
  local lazy = require("lazy.core.config")
  local readable, lock = pcall(function()
    return vim.json.decode(table.concat(vim.fn.readfile(lazy.options.lockfile), "\n"))
  end)
  if not readable or type(lock) ~= "table" then
    table.insert(errors, "Cannot read " .. lazy.options.lockfile .. " — restore the lockfile")
    return errors
  end
  for name, plugin in pairs(lazy.plugins) do
    local info = require("lazy.manage.git").info(plugin.dir)
    check(info and lock[name] and info.commit == lock[name].commit, name .. " differs from lockfile — check :Lazy")
  end
  return errors
end

function M.check()
  vim.health.start("Neovim configuration")
  local errors = M.problems()
  if #errors == 0 then
    vim.health.ok("Tools, Mason packages, parsers and plugin revisions checked")
  end
  for _, message in ipairs(errors) do
    vim.health.error(message)
  end
end

return M

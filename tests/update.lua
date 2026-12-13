-- Run only in the disposable copy created by clean.sh.
local root = assert(vim.env.NVIM_UPDATE_SANDBOX, "Run make test-updates")
local config = require("lazy.core.config")
local function verify(path, expected)
  assert(vim.uv.fs_realpath(path) == root .. "/" .. expected, "Refusing to update outside temporary tree: " .. path)
end
verify(config.options.lockfile, "config/nvim/lazy-lock.json")
verify(config.options.root, "data/nvim/lazy")
for name, plugin in pairs(config.plugins) do
  verify(plugin.dir, "data/nvim/lazy/" .. name)
end
require("lazy").update({ wait = true, show = false })
for name, plugin in pairs(config.plugins) do
  assert(not require("lazy.core.plugin").has_errors(plugin), "Update failed for " .. name)
end
vim.cmd("qa!")

-- mason-lspconfig skips ensure_installed in headless sessions.
assert(vim.v.errmsg == "", vim.v.errmsg)
local tools = require("config.tools")
require("mason-registry").refresh()
local packages = tools.packages()
local missing = tools.missing(packages)
if #missing > 0 then
  vim.cmd("MasonInstall --quiet " .. table.concat(missing, " "))
end
assert(#tools.missing(packages) == 0, "Incomplete Mason installation")
tools.install_task:wait(300000)
local installed = require("nvim-treesitter").get_installed("parsers")
for _, lang in ipairs(tools.parsers) do
  assert(vim.list_contains(installed, lang), "Missing parser " .. lang)
end
for name, plugin in pairs(require("lazy.core.config").plugins) do
  assert(not require("lazy.core.plugin").has_errors(plugin), "Plugin installation failed for " .. name)
end
print("Plugins, parsers and Mason packages ready")
vim.cmd("qa!")

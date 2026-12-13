-- Keep the real plugin specs, but never bootstrap, update or install during a test.
local path = vim.fn.stdpath("data") .. "/lazy/"
local rtp = vim.o.rtp
for _, name in ipairs({ "lazy.nvim", "mason.nvim", "nvim-treesitter" }) do
  vim.opt.rtp:prepend(path .. name)
end
local lazy = require("lazy")
local setup = lazy.setup
lazy.setup = function(spec, opts)
  opts = vim.tbl_deep_extend("force", opts or {}, {
    install = { missing = false },
    checker = { enabled = false },
    change_detection = { enabled = false },
  })
  setup(spec, opts)
end
require("mason-registry").refresh = function(callback)
  callback(true, {})
end
require("nvim-treesitter").install = function(languages)
  vim.g.test_parsers = languages
end
vim.o.rtp = rtp
dofile(vim.fn.stdpath("config") .. "/init.lua")
vim.g.test_started = true

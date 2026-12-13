-- Bootstrap lazy.nvim
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.uv.fs_stat(lazypath) then
  local lock = vim.fn.stdpath("config") .. "/lazy-lock.json"
  local pin = vim.json.decode(table.concat(vim.fn.readfile(lock), "\n"))["lazy.nvim"].commit
  local output = vim.fn.system({
    "git",
    "clone",
    "--filter=blob:none",
    "https://github.com/folke/lazy.nvim.git",
    "--no-checkout",
    lazypath,
  })
  if vim.v.shell_error ~= 0 then
    error("Failed to install lazy.nvim\n" .. output)
  end
  output = vim.fn.system({ "git", "-C", lazypath, "checkout", "--detach", pin })
  if vim.v.shell_error ~= 0 then
    vim.fn.delete(lazypath, "rf")
    error("Failed to check out locked lazy.nvim\n" .. output)
  end
end
vim.opt.rtp:prepend(lazypath)

-- Load all plugin specs from lua/plugins/
require("lazy").setup("plugins")

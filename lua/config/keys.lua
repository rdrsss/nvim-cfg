local map = vim.keymap.set

-- Window navigation
map("n", "<C-h>", "<C-w>h", { desc = "Go to left window" })
map("n", "<C-j>", "<C-w>j", { desc = "Go to lower window" })
map("n", "<C-k>", "<C-w>k", { desc = "Go to upper window" })
map("n", "<C-l>", "<C-w>l", { desc = "Go to right window" })

-- Buffer navigation
map("n", "<S-h>", "<cmd>bprevious<cr>", { desc = "Prev buffer" })
map("n", "<S-l>", "<cmd>bnext<cr>", { desc = "Next buffer" })

-- Clear search highlight
map("n", "<leader>/", "<cmd>nohlsearch<cr>", { desc = "Clear search highlight" })
map("n", "<Esc>", "<cmd>nohlsearch<cr>", { desc = "Clear search highlight" })

-- Centered vertical movement
map("n", "<C-d>", "<C-d>zz", { desc = "Half page down (centered)" })
map("n", "<C-u>", "<C-u>zz", { desc = "Half page up (centered)" })

-- Move lines in visual mode
map("x", "J", ":m '>+1<cr>gv=gv", { desc = "Move line down" })
map("x", "K", ":m '<-2<cr>gv=gv", { desc = "Move line up" })

-- Diagnostics
map("n", "]e", function()
  vim.diagnostic.jump({ count = 1, severity = vim.diagnostic.severity.ERROR })
end, { desc = "Next error" })
map("n", "[e", function()
  vim.diagnostic.jump({ count = -1, severity = vim.diagnostic.severity.ERROR })
end, { desc = "Previous error" })
map("n", "<leader>xl", vim.diagnostic.setloclist, { desc = "Buffer diagnostics in location list" })
map("n", "<leader>xq", vim.diagnostic.setqflist, { desc = "All diagnostics in quickfix" })

-- Project commands and sessions
local project = require("config.project")
for key, action in pairs({ b = "build", r = "run", t = "test" }) do
  map("n", "<leader>b" .. key, function()
    project.run(action)
  end, { desc = "Project " .. action })
end
map("n", "<leader>bc", project.stop, { desc = "Stop project command" })
map("n", "<leader>bq", "<cmd>botright copen<cr>", { desc = "Open quickfix output" })
map("n", "<leader>ps", project.save, { desc = "Save project session" })
map("n", "<leader>pr", project.restore, { desc = "Restore project session" })
map("n", "<leader>pt", project.terminal, { desc = "Toggle project terminal" })
map("n", "<leader>pe", project.toggle_env, { desc = "Load or unload project .env" })

vim.filetype.add({ extension = { rest = "http" } })
vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("config_http", { clear = true }),
  pattern = "http",
  callback = function(event)
    map("n", "<leader>ar", require("config.http").send, { buffer = event.buf, desc = "Send HTTP request under cursor" })
  end,
})

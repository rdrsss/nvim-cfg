local autocmd = vim.api.nvim_create_autocmd
local augroup = vim.api.nvim_create_augroup

-- Both a private alias and a private symlink target need protection.
-- Resolve again on writes because a link can change after opening.
local function private(path)
  local name = vim.fs.basename(path)
  return name == ".env" or name:match("^%.env%.") or name:match("%.dbout$")
end

autocmd({ "BufReadPre", "BufNewFile", "BufFilePost", "BufWritePre", "FileWritePre" }, {
  group = augroup("private_buffers", { clear = true }),
  callback = function(event)
    if event.file == "" or not (private(event.file) or private(vim.fn.resolve(event.file))) then
      return
    end
    local opts = vim.bo[event.buf]
    opts.swapfile = false
    opts.undofile = false
    opts.modeline = false
  end,
})

-- Highlight on yank
autocmd("TextYankPost", {
  group = augroup("highlight_yank", { clear = true }),
  callback = function()
    local highlight = vim.hl.hl_op or vim.hl.on_yank
    highlight()
  end,
})

-- Resize splits on window resize
autocmd("VimResized", {
  group = augroup("resize_splits", { clear = true }),
  callback = function()
    local win = vim.api.nvim_get_current_win()
    vim.cmd("tabdo wincmd =")
    vim.api.nvim_set_current_win(win)
  end,
})

-- Go to last cursor position on file open
autocmd("BufReadPost", {
  group = augroup("last_loc", { clear = true }),
  callback = function(event)
    local mark = vim.api.nvim_buf_get_mark(event.buf, '"')
    local lcount = vim.api.nvim_buf_line_count(event.buf)
    if mark[1] > 0 and mark[1] <= lcount then
      pcall(vim.api.nvim_win_set_cursor, 0, mark)
    end
  end,
})

-- Modelines run after BufReadPost and could override the lightweight filetype.
autocmd("BufReadPost", {
  group = augroup("large_file", { clear = true }),
  callback = function(event)
    local stat = vim.uv.fs_stat(event.file)
    vim.b[event.buf].large_file = stat and stat.size >= 2 * 1024 * 1024 or false
    if vim.b[event.buf].large_file then
      vim.bo[event.buf].modeline = false
      vim.cmd("setfiletype bigfile")
    end
  end,
})

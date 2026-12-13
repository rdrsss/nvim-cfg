return {
  "nvim-treesitter/nvim-treesitter-textobjects",
  branch = "main",
  dependencies = { "nvim-treesitter/nvim-treesitter" },
  event = { "BufReadPost", "BufNewFile" },
  config = function()
    require("nvim-treesitter-textobjects").setup({ select = { lookahead = true } })
    local select = require("nvim-treesitter-textobjects.select")
    local move = require("nvim-treesitter-textobjects.move")
    for key, name in pairs({ f = "function", c = "class", a = "parameter" }) do
      vim.keymap.set({ "x", "o" }, "a" .. key, function()
        select.select_textobject("@" .. name .. ".outer", "textobjects")
      end, { desc = "Around " .. name })
      vim.keymap.set({ "x", "o" }, "i" .. key, function()
        select.select_textobject("@" .. name .. ".inner", "textobjects")
      end, { desc = "Inside " .. name })
    end
    for key, name in pairs({ m = "function", a = "parameter" }) do
      vim.keymap.set({ "n", "x", "o" }, "]" .. key, function()
        move.goto_next_start("@" .. name .. ".outer", "textobjects")
      end, { desc = "Next " .. name })
      vim.keymap.set({ "n", "x", "o" }, "[" .. key, function()
        move.goto_previous_start("@" .. name .. ".outer", "textobjects")
      end, { desc = "Previous " .. name })
    end
  end,
}

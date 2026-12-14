return {
  "tpope/vim-dadbod",
  cmd = "DB",
  init = function()
    require("config.filekeys")("sql", {
      { "<leader>sq", "<cmd>%DB<cr>", desc = "Execute SQL buffer" },
      { "<leader>sq", ":DB<cr>", mode = "x", desc = "Execute selected SQL lines" },
    })
  end,
}

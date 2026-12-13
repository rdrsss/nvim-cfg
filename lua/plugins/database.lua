return {
  "tpope/vim-dadbod",
  cmd = "DB",
  keys = {
    { "<leader>sq", "<cmd>%DB<cr>", ft = "sql", desc = "Execute SQL buffer" },
    { "<leader>sq", ":DB<cr>", mode = "x", ft = "sql", desc = "Execute selected SQL lines" },
  },
}

return {
  "nvim-treesitter/nvim-treesitter-context",
  main = "treesitter-context",
  event = { "BufReadPost", "BufNewFile" },
  keys = {
    { "<leader>tc", "<cmd>TSContext toggle<cr>", desc = "Toggle Treesitter context" },
  },
  opts = {
    max_lines = 3,
    on_attach = function(buf)
      return vim.bo[buf].buftype == "" and not vim.b[buf].large_file
    end,
  },
}

return {
  "sindrets/diffview.nvim",
  dependencies = { "nvim-lua/plenary.nvim", "nvim-tree/nvim-web-devicons" },
  cmd = { "DiffviewOpen", "DiffviewFileHistory", "DiffviewClose" },
  keys = {
    { "<leader>gd", "<cmd>DiffviewOpen<cr>", desc = "Diff working tree and index" },
    { "<leader>gf", "<cmd>DiffviewFileHistory %<cr>", desc = "Current file history" },
    { "<leader>gl", "<cmd>DiffviewFileHistory<cr>", desc = "Repository history" },
    { "<leader>gc", "<cmd>DiffviewClose<cr>", desc = "Close diff or history" },
  },
  opts = {},
}

return {
  "folke/which-key.nvim",
  event = "VeryLazy",
  opts = {
    spec = {
      { "<leader>c", group = "code" },
      { "<leader>f", group = "find" },
      { "<leader>g", group = "github (octo)" },
      { "<leader>h", group = "git hunks" },
      { "<leader>m", group = "markdown" },
      { "<leader>t", group = "toggles" },
      { "<leader>x", group = "diagnostics" },
      { "<leader>r", group = "rename" },
    },
  },
}

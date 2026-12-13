return {
  "selimacerbas/mdkite.nvim",
  dependencies = { { "selimacerbas/kitehost.nvim", lazy = true } },
  cmd = "MdKite",
  keys = {
    { "<leader>mp", "<cmd>MdKite toggle<cr>", ft = "markdown", desc = "Toggle Markdown browser preview" },
    { "<leader>mr", "<cmd>MdKite refresh<cr>", ft = "markdown", desc = "Refresh Markdown browser preview" },
  },
  opts = function()
    return {
      instance_mode = "multi",
      host = "127.0.0.1",
      workspace_dir = vim.fn.tempname(),
      allow_raw_html = false,
    }
  end,
}

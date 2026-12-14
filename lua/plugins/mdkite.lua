return {
  "selimacerbas/mdkite.nvim",
  dependencies = { { "selimacerbas/kitehost.nvim", lazy = true } },
  cmd = "MdKite",
  init = function()
    require("config.filekeys")("markdown", {
      { "<leader>mp", "<cmd>MdKite toggle<cr>", desc = "Toggle Markdown browser preview" },
      { "<leader>mr", "<cmd>MdKite refresh<cr>", desc = "Refresh Markdown browser preview" },
    })
  end,
  opts = function()
    return {
      instance_mode = "multi",
      host = "127.0.0.1",
      workspace_dir = vim.fn.tempname(),
      allow_raw_html = false,
    }
  end,
}

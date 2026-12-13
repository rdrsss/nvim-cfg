return {
  "lukas-reineke/indent-blankline.nvim",
  main = "ibl",
  event = { "BufReadPost", "BufNewFile" },
  keys = {
    {
      "<leader>ti",
      function()
        vim.b.indent_guides_disabled = not vim.b.indent_guides_disabled
        require("ibl").setup_buffer(0, { enabled = not vim.b.indent_guides_disabled })
      end,
      desc = "Toggle indent guides in this buffer",
    },
  },
  opts = {
    scope = { enabled = false },
    exclude = { filetypes = { "bigfile", "neo-tree", "trouble", "grug-far" } },
  },
}

return {
  "folke/flash.nvim",
  keys = {
    {
      "<leader>j",
      function()
        require("flash").jump()
      end,
      mode = { "n", "x", "o" },
      desc = "Jump to visible text",
    },
  },
  opts = {
    modes = { char = { enabled = false } },
    jump = { autojump = true },
  },
}

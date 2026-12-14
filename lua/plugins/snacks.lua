return {
  "folke/snacks.nvim",
  event = "UIEnter",
  keys = {
    {
      "<leader>nh",
      function()
        require("snacks").notifier.show_history()
      end,
      desc = "Notification history",
    },
    {
      "<leader>nd",
      function()
        require("snacks").notifier.hide()
      end,
      desc = "Dismiss notifications",
    },
  },
  opts = {
    notifier = { enabled = true, timeout = 3000 },
    dashboard = {
      enabled = true,
      width = 44,
      sections = {
        { header = "N E O V I M", align = "center", padding = 1 },
        { icon = " ", key = "f", desc = "Find files", action = "<leader>ff" },
        { icon = " ", key = "n", desc = "New file", action = ":enew" },
        { icon = " ", key = "r", desc = "Recent files", action = "<leader>fo", padding = 1 },
        { icon = " ", key = "p", desc = "Recent projects", action = "<leader>pp" },
        { icon = " ", key = "s", desc = "Restore session", action = "<leader>pr", padding = 1 },
        { icon = " ", key = "c", desc = "Commands", action = "<leader>fc" },
        { icon = " ", key = "k", desc = "Keymaps", action = "<leader>fk" },
        { icon = " ", key = "q", desc = "Quit", action = ":quit" },
      },
    },
  },
}

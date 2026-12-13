return {
  "kristijanhusak/vim-dadbod-ui",
  dependencies = { "tpope/vim-dadbod" },
  cmd = { "DBUI", "DBUIToggle", "DBUIAddConnection", "DBUIFindBuffer" },
  keys = {
    { "<leader>sb", "<cmd>DBUIToggle<cr>", desc = "Toggle database browser" },
  },
  config = function()
    local path = vim.g.db_ui_save_location
    vim.fn.mkdir(path, "p", 448)
    if vim.fn.setfperm(path, "rwx------") ~= 1 then
      vim.notify("Cannot restrict database directory permissions: " .. path, vim.log.levels.WARN)
    end
  end,
  init = function()
    vim.g.db_ui_execute_on_save = 0
    vim.g.db_ui_disable_mappings_sql = 1
    vim.g.db_ui_use_nerd_fonts = 1
    vim.g.db_ui_save_location = vim.fn.stdpath("data") .. "/db_ui"
  end,
}

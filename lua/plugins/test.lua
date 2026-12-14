return {
  "vim-test/vim-test",
  cmd = { "TestNearest", "TestFile", "TestSuite", "TestLast", "TestVisit" },
  keys = {
    { "<leader>bn", "<cmd>TestNearest<cr>", desc = "Run nearest test" },
    { "<leader>bf", "<cmd>TestFile<cr>", desc = "Test current file" },
    { "<leader>bs", "<cmd>TestSuite<cr>", desc = "Run test suite" },
    { "<leader>bl", "<cmd>TestLast<cr>", desc = "Repeat last test" },
  },
  config = function()
    if vim.fn.executable("pytest") == 1 and not vim.g["test#python#pytest#executable"] then
      vim.g["test#python#pytest#executable"] = "pytest"
    end
    vim.g["test#strategy"] = "quickfix"
    vim.g["test#custom_strategies"] = {
      quickfix = function(command)
        -- TestLast and alternate-file runs can target a different project. Never pass cwd dotenv.
        require("config.project").execute({ vim.o.shell, "-c", command }, vim.fn.getcwd())
      end,
    }
  end,
}

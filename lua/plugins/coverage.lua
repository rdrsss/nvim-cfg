return {
  "andythigpen/nvim-coverage",
  dependencies = { "nvim-lua/plenary.nvim" },
  cmd = { "Coverage", "CoverageLoad", "CoverageLoadLcov", "CoverageToggle", "CoverageSummary", "CoverageClear" },
  keys = {
    {
      "<leader>vr",
      function()
        local buf = vim.api.nvim_get_current_buf()
        local root = vim.fs.root(buf, "go.mod")
        if not root then
          return vim.notify("Open a Go module to run coverage", vim.log.levels.WARN)
        end
        require("config.project").execute({ "go", "test", "-coverprofile=coverage.out", "./..." }, root, function()
          if vim.api.nvim_buf_is_valid(buf) and vim.fs.root(buf, "go.mod") == root then
            vim.api.nvim_buf_call(buf, function()
              require("coverage").load(true)
            end)
          end
        end)
      end,
      ft = "go",
      desc = "Run Go tests with coverage",
    },
    { "<leader>vl", "<cmd>Coverage<cr>", desc = "Load and show coverage" },
    { "<leader>vt", "<cmd>CoverageToggle<cr>", desc = "Toggle coverage signs" },
    { "<leader>vs", "<cmd>CoverageSummary<cr>", desc = "Show coverage summary" },
    { "<leader>vc", "<cmd>CoverageClear<cr>", desc = "Clear coverage signs" },
  },
  opts = {
    lang = {
      go = {
        coverage_file = function()
          return (vim.fs.root(0, "go.mod") or vim.fn.getcwd()) .. "/coverage.out"
        end,
      },
    },
  },
}

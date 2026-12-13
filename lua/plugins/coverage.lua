return {
  "andythigpen/nvim-coverage",
  dependencies = { "nvim-lua/plenary.nvim" },
  cmd = { "Coverage", "CoverageLoad", "CoverageLoadLcov", "CoverageToggle", "CoverageSummary", "CoverageClear" },
  keys = {
    { "<leader>vl", "<cmd>Coverage<cr>", desc = "Load and show coverage" },
    { "<leader>vt", "<cmd>CoverageToggle<cr>", desc = "Toggle coverage signs" },
    { "<leader>vs", "<cmd>CoverageSummary<cr>", desc = "Show coverage summary" },
    { "<leader>vc", "<cmd>CoverageClear<cr>", desc = "Clear coverage signs" },
  },
  opts = {},
}

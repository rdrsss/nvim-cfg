return {
  "andythigpen/nvim-coverage",
  dependencies = { "nvim-lua/plenary.nvim" },
  cmd = { "Coverage", "CoverageLoad", "CoverageLoadLcov", "CoverageToggle", "CoverageSummary", "CoverageClear" },
  init = function()
    require("config.filekeys")("go", {
      {
        "<leader>vr",
        function()
          local buf = vim.api.nvim_get_current_buf()
          local root = vim.fs.root(buf, "go.mod")
          if not root then
            return vim.notify("Open a Go module to run coverage", vim.log.levels.WARN)
          end
          local project = require("config.project")
          project.execute({ "go", "test", "-coverprofile=coverage.out", "./..." }, root, {
            env = project.env(root),
            on_success = function()
              if vim.api.nvim_buf_is_valid(buf) and vim.fs.root(buf, "go.mod") == root then
                vim.api.nvim_buf_call(buf, function()
                  require("coverage").load(true)
                end)
              end
            end,
          })
        end,
        desc = "Run Go tests with coverage",
      },
    })
  end,
  keys = {
    { "<leader>vl", "<cmd>Coverage<cr>", desc = "Load and show coverage" },
    { "<leader>vt", "<cmd>CoverageToggle<cr>", desc = "Toggle coverage signs" },
    { "<leader>vs", "<cmd>CoverageSummary<cr>", desc = "Show coverage summary" },
    { "<leader>vc", "<cmd>CoverageClear<cr>", desc = "Clear coverage signs" },
  },
  config = function(_, opts)
    require("coverage").setup(opts)
    -- The Go parser strips the module prefix. Restore absolute paths before
    -- sign placement so identical filenames in other modules cannot match.
    local go = require("coverage.languages.go")
    local load = go.load
    go.load = function(callback)
      local root = vim.fs.dirname(opts.lang.go.coverage_file())
      load(function(report)
        local files = {}
        for name, data in pairs(report.files) do
          local path = vim.fs.abspath(vim.fs.joinpath(root, name))
          if vim.fs.relpath(root, path) then
            files[path] = data
          end
        end
        report.files = files
        callback(report)
      end)
    end
  end,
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

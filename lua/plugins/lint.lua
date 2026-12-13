return {
  "mfussenegger/nvim-lint",
  ft = { "sql", "python", "sh", "bash" },
  config = function()
    local lint = require("lint")
    lint.linters_by_ft = {
      sql = { "sqlfluff" },
      python = { "ruff" },
      sh = { "shellcheck" },
      bash = { "shellcheck" },
    }
    -- Always check the buffer, including changes that haven't been saved.
    lint.linters.shellcheck.args = { "--format", "json1", "-" }

    -- SQLFluff sends configuration errors (including a missing dialect) to stderr.
    local sqlfluff = lint.linters.sqlfluff
    sqlfluff.stream = "both"
    sqlfluff.args = {
      "lint",
      "--format=json",
      "--stdin-filename",
      function()
        return vim.api.nvim_buf_get_name(0)
      end,
      "-",
    }

    vim.api.nvim_create_autocmd({ "FileType", "BufWritePost", "InsertLeave" }, {
      group = vim.api.nvim_create_augroup("config_lint", { clear = true }),
      callback = function(event)
        if lint.linters_by_ft[vim.bo[event.buf].filetype] and vim.bo[event.buf].buftype == "" then
          local path = vim.api.nvim_buf_get_name(event.buf)
          lint.try_lint(nil, { cwd = vim.fs.dirname(path) })
        end
      end,
    })
  end,
}

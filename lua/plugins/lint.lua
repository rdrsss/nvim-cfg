return {
  "mfussenegger/nvim-lint",
  ft = "sql",
  config = function()
    local lint = require("lint")
    lint.linters_by_ft = { sql = { "sqlfluff" } }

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
        if vim.bo[event.buf].filetype == "sql" then
          local path = vim.api.nvim_buf_get_name(event.buf)
          lint.try_lint(nil, { cwd = vim.fs.dirname(path) })
        end
      end,
    })
  end,
}

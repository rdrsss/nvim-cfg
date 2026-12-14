return {
  "mfussenegger/nvim-lint",
  ft = { "sql", "python", "sh", "bash", "javascript", "javascriptreact", "typescript", "typescriptreact" },
  config = function()
    local lint = require("lint")
    lint.linters_by_ft = {
      sql = { "sqlfluff" },
      javascript = { "eslint_d" },
      javascriptreact = { "eslint_d" },
      typescript = { "eslint_d" },
      typescriptreact = { "eslint_d" },
      python = { "ruff" },
      sh = { "shellcheck" },
      bash = { "shellcheck" },
    }
    local eslint_configs = {
      "eslint.config.js",
      "eslint.config.mjs",
      "eslint.config.cjs",
      "eslint.config.ts",
      "eslint.config.mts",
      "eslint.config.cts",
    }
    -- Tie each daemon to this editor and let it resolve the project's ESLint.
    lint.linters.eslint_d.env = vim.tbl_extend("force", vim.fn.environ(), { ESLINT_D_PPID = tostring(vim.fn.getpid()) })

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
        local linters = lint.linters_by_ft[vim.bo[event.buf].filetype]
        if not linters or vim.bo[event.buf].buftype ~= "" then
          return
        end
        local cwd = vim.fs.dirname(vim.api.nvim_buf_get_name(event.buf))
        if linters[1] == "eslint_d" then
          cwd = vim.fs.root(event.buf, { eslint_configs })
          if not cwd then
            vim.diagnostic.reset(lint.get_namespace("eslint_d"), event.buf)
            return
          end
        end
        vim.api.nvim_buf_call(event.buf, function()
          lint.try_lint(nil, { cwd = cwd })
        end)
      end,
    })
  end,
}

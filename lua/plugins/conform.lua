return {
  "stevearc/conform.nvim",
  event = { "BufWritePre" },
  cmd = { "ConformInfo" },
  keys = {
    {
      "<leader>cf",
      function()
        require("conform").format({ async = true, lsp_format = "fallback" })
      end,
      desc = "Format buffer",
    },
  },
  opts = {
    formatters = {
      sqlfluff = {
        args = { "fix", "--stdin-filename", "$FILENAME", "-" },
        cwd = function(_, ctx)
          return ctx.dirname
        end,
      },
    },
    formatters_by_ft = {
      c = { "clang-format" },
      cpp = { "clang-format" },
      go = { "gofmt" },
      lua = { "stylua" },
      python = { "ruff_format", "ruff_organize_imports" },
      rust = { "rustfmt" },
      sql = { "sqlfluff" },
      zig = { "zigfmt" },
    },
    format_on_save = function(bufnr)
      local ft = vim.bo[bufnr].filetype
      return {
        timeout_ms = ft == "sql" and 3000 or 1000,
        lsp_format = "fallback",
      }
    end,
  },
}

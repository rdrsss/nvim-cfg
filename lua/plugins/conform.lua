return {
  "stevearc/conform.nvim",
  event = { "BufWritePre" },
  cmd = { "ConformInfo" },
  keys = {
    {
      "<leader>tf",
      function()
        vim.b.disable_autoformat = not vim.b.disable_autoformat
        vim.notify("Format on save " .. (vim.b.disable_autoformat and "disabled" or "enabled") .. " for this buffer")
      end,
      desc = "Toggle format on save",
    },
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
      prettier = { require_cwd = true },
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
      javascript = { "prettier" },
      javascriptreact = { "prettier" },
      typescript = { "prettier" },
      typescriptreact = { "prettier" },
      zig = { "zigfmt" },
    },
    format_on_save = function(bufnr)
      if vim.b[bufnr].large_file or vim.b[bufnr].disable_autoformat then
        return
      end
      local ft = vim.bo[bufnr].filetype
      return {
        timeout_ms = ft == "sql" and 3000 or 1000,
        lsp_format = "fallback",
      }
    end,
  },
}

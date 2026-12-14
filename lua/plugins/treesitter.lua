return {
  "nvim-treesitter/nvim-treesitter",
  build = ":TSUpdate",
  lazy = false,
  config = function()
    local tools = require("config.tools")
    tools.parsers = {
      "lua",
      "vim",
      "vimdoc",
      "bash",
      "json",
      "toml",
      "cmake",
      "yaml",
      "markdown",
      "markdown_inline",
      "python",
      "go",
      "gomod",
      "gosum",
      "javascript",
      "typescript",
      "tsx",
      "html",
      "css",
      "c",
      "cpp",
      "rust",
      "sql",
      "graphql",
      "zig",
      "proto",
    }

    tools.install_task = require("nvim-treesitter").install(tools.parsers)

    vim.api.nvim_create_autocmd("FileType", {
      group = vim.api.nvim_create_augroup("config_treesitter", { clear = true }),
      callback = function(args)
        if vim.b[args.buf].large_file then
          return
        end
        local lang = vim.treesitter.language.get_lang(vim.bo[args.buf].filetype)
        if lang and vim.treesitter.language.add(lang) then
          vim.treesitter.start(args.buf, lang)
        end
      end,
    })
  end,
}

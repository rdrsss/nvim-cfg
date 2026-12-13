return {
  "nvim-treesitter/nvim-treesitter",
  build = ":TSUpdate",
  lazy = false,
  config = function()
    require("nvim-treesitter").install({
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
    })

    vim.api.nvim_create_autocmd("FileType", {
      group = vim.api.nvim_create_augroup("config_treesitter", { clear = true }),
      callback = function(args)
        local lang = vim.treesitter.language.get_lang(vim.bo[args.buf].filetype)
        if lang and vim.treesitter.language.add(lang) then
          vim.treesitter.start(args.buf, lang)
        end
      end,
    })
  end,
}

return {
  "windwp/nvim-ts-autotag",
  ft = { "html", "javascriptreact", "typescriptreact" },
  opts = {
    -- The plugin also listens for later FileType events in plain JS and TS.
    opts = { enable_close = false, enable_rename = false },
    per_filetype = {
      html = { enable_close = true },
      javascriptreact = { enable_close = true },
      typescriptreact = { enable_close = true },
    },
  },
}

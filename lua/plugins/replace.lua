return {
  "MagicDuck/grug-far.nvim",
  cmd = "GrugFar",
  keys = {
    {
      "<leader>fR",
      function()
        local root = require("config.project").root()
        require("grug-far").open({ prefills = { paths = vim.fn.escape(root, " ") } })
      end,
      desc = "Find and replace in project",
    },
  },
  opts = function()
    -- Space is both leader and localleader. Keep panel actions off existing prefixes.
    local keys = vim.deepcopy(require("grug-far.opts").defaultOptions.keymaps)
    for _, map in pairs(keys) do
      if map.n then
        map.n = map.n:gsub("^<localleader>", "<localleader>R")
      end
    end
    return { keymaps = keys }
  end,
}

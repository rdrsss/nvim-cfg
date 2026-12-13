return {
  "lewis6991/gitsigns.nvim",
  event = { "BufReadPost", "BufNewFile" },
  init = function()
    vim.api.nvim_create_user_command("BranchReview", function(opts)
      require("config.review").toggle(opts.fargs[1])
    end, { nargs = "?", desc = "Toggle review against a Git ref" })
  end,
  keys = {
    { "<leader>hv", "<cmd>BranchReview<cr>", desc = "Toggle branch review" },
  },
  opts = {
    current_line_blame = true,
    current_line_blame_opts = {
      delay = 300,
    },
    on_attach = function(bufnr)
      if vim.b[bufnr].large_file then
        return false
      end
      local gs = package.loaded.gitsigns
      local review = require("config.review")
      if review.includes(bufnr) then
        -- Gitsigns creates its cache entry after on_attach returns.
        vim.schedule(function()
          review.attach(bufnr)
        end)
      end
      local map = function(mode, l, r, desc)
        vim.keymap.set(mode, l, r, { buffer = bufnr, desc = desc })
      end

      map("n", "]h", function()
        gs.nav_hunk("next")
      end, "Next hunk")
      map("n", "[h", function()
        gs.nav_hunk("prev")
      end, "Prev hunk")
      local function index_action(action)
        return function()
          if review.includes(bufnr) then
            return vim.notify("Exit branch review before changing hunks", vim.log.levels.WARN)
          end
          action()
        end
      end
      map("n", "<leader>hs", index_action(gs.stage_hunk), "Stage hunk")
      map("n", "<leader>hr", index_action(gs.reset_hunk), "Reset hunk")
      map("n", "<leader>hd", gs.preview_hunk_inline, "Preview deleted lines inline")
      map("n", "<leader>hw", gs.toggle_word_diff, "Toggle word diff")
      map("n", "<leader>hp", gs.preview_hunk, "Preview hunk")
      map("n", "<leader>hb", gs.toggle_current_line_blame, "Toggle line blame")
    end,
  },
}

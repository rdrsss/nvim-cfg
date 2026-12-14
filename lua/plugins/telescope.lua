local project = require("config.project")

local function recent_projects()
  local roots = project.recent()
  if #roots == 0 then
    return vim.notify("No recent projects found")
  end
  local actions = require("telescope.actions")
  require("telescope.pickers")
    .new({}, {
      prompt_title = "Recent projects",
      finder = require("telescope.finders").new_table({ results = roots }),
      sorter = require("telescope.config").values.generic_sorter({}),
      attach_mappings = function(buf)
        actions.select_default:replace(function()
          local entry = require("telescope.actions.state").get_selected_entry()
          if entry then
            actions.close(buf)
            require("telescope.builtin").find_files({ cwd = entry.value })
          end
        end)
        return true
      end,
    })
    :find()
end

return {
  "nvim-telescope/telescope.nvim",
  cmd = "Telescope",
  branch = "master",
  dependencies = {
    "nvim-lua/plenary.nvim",
    { "nvim-telescope/telescope-fzf-native.nvim", build = "make" },
  },
  keys = {
    { "<leader>fc", "<cmd>Telescope commands<cr>", desc = "Search commands" },
    { "<leader>fk", "<cmd>Telescope keymaps show_plug=false<cr>", desc = "Search keymaps" },
    { "<leader>pp", recent_projects, desc = "Browse recent projects" },
    {
      "<leader>pf",
      function()
        require("telescope.builtin").find_files({ cwd = project.root() })
      end,
      desc = "Find project files",
    },
    {
      "<leader>pg",
      function()
        require("telescope.builtin").live_grep({ cwd = project.root() })
      end,
      desc = "Grep project",
    },
    { "<leader>ff", "<cmd>Telescope find_files<cr>", desc = "Find files" },
    { "<leader>fg", "<cmd>Telescope live_grep<cr>", desc = "Live grep" },
    { "<leader>fb", "<cmd>Telescope buffers<cr>", desc = "Buffers" },
    { "<leader>fh", "<cmd>Telescope help_tags<cr>", desc = "Help tags" },
    { "<leader>fw", "<cmd>Telescope grep_string<cr>", desc = "Search word under cursor" },
    { "<leader>fd", "<cmd>Telescope diagnostics<cr>", desc = "Diagnostics" },
    { "<leader>fr", "<cmd>Telescope resume<cr>", desc = "Resume last search" },
    { "<leader>fo", "<cmd>Telescope oldfiles<cr>", desc = "Recent files" },
    { "<leader>fs", "<cmd>Telescope lsp_document_symbols<cr>", desc = "Document symbols" },
  },
  config = function()
    local telescope = require("telescope")
    telescope.setup({
      defaults = {
        sorting_strategy = "ascending",
        layout_config = {
          prompt_position = "top",
        },
      },
      extensions = {
        fzf = {
          fuzzy = true,
          override_generic_sorter = true,
          override_file_sorter = true,
          case_mode = "smart_case",
        },
      },
    })
    telescope.load_extension("fzf")
  end,
}

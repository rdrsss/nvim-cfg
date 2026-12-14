return function(T)
  local plugins = require("lazy.core.config").plugins
  local bindings = {}
  local function collect(mode, lhs, opts, ft)
    for _, m in ipairs(type(mode) == "table" and mode or { mode or "n" }) do
      table.insert(bindings, { mode = m, key = lhs, desc = opts and opts.desc, ft = ft })
    end
  end
  for _, plugin in pairs(plugins) do
    for _, key in ipairs(plugin.keys or {}) do
      collect(key.mode, key[1], key, key.ft)
    end
  end

  -- Record direct registrations before a later mapping can overwrite them.
  T.test("collect global, Git, LSP and filetype bindings", function()
    T.open("bindings.txt", { "GET http://127.0.0.1:1/" })
    local set, client, system = vim.keymap.set, vim.lsp.get_client_by_id, vim.system
    vim.keymap.set = function(mode, lhs, _, opts)
      collect(mode, lhs, opts)
    end
    local ok, err = pcall(function()
      dofile(T.root .. "/lua/config/keys.lua")
      plugins["nvim-treesitter-textobjects"].config()
      plugins["gitsigns.nvim"].opts.on_attach(vim.api.nvim_get_current_buf())
      vim.lsp.get_client_by_id = function()
        return {
          supports_method = function()
            return true
          end,
          server_capabilities = {},
        }
      end
      vim.api.nvim_exec_autocmds("LspAttach", { group = "config_lsp", data = { client_id = -1 } })
      for _, ft in ipairs({ "sql", "markdown", "go", "http" }) do
        vim.api.nvim_exec_autocmds("FileType", { group = "config_filekeys", pattern = ft })
      end
      vim.system = function()
        return {
          is_closing = function()
            return true
          end,
        }
      end
      require("config.http").send()
    end)
    vim.keymap.set, vim.lsp.get_client_by_id, vim.system = set, client, system
    assert(ok, err)
  end)

  T.test("mappings have hints and leader prefixes have which-key groups", function()
    local groups = {}
    for _, item in ipairs(plugins["which-key.nvim"].opts.spec) do
      groups[item[1]] = item.group
    end
    for _, binding in ipairs(bindings) do
      assert(binding.desc and binding.desc:match("%S"), "missing description for " .. binding.key)
      local group = binding.key:match("^(<leader>.).")
      assert(not group or groups[group], "missing group for " .. binding.key)
    end
  end)

  T.test("no duplicate or shadowed bindings in overlapping modes and filetypes", function()
    for i, a in ipairs(bindings) do
      for j = 1, i - 1 do
        local b = bindings[j]
        if a.mode == b.mode and (not a.ft or not b.ft or a.ft == b.ft) then
          assert(
            not vim.startswith(a.key, b.key) and not vim.startswith(b.key, a.key),
            a.mode .. " collision between " .. a.key .. " and " .. b.key
          )
        end
      end
    end
  end)

  T.test("README and configured leader shortcuts agree both ways", function()
    local readme = table.concat(vim.fn.readfile(T.root .. "/README.md"), "\n")
    local keys = {}
    for _, binding in ipairs(bindings) do
      if vim.startswith(binding.key, "<leader>") then
        keys[binding.key] = true
      end
    end
    -- grug-far derives its buffer-local shortcuts from upstream defaults.
    for _, action in pairs(plugins["grug-far.nvim"].opts().keymaps) do
      if action.n then
        keys[action.n:gsub("<localleader>", "<leader>")] = true
      end
    end
    for key in readme:gmatch("`(<leader>[^`]+)`") do
      assert(keys[key], "stale shortcut " .. key)
    end
    for _, binding in ipairs(bindings) do
      if vim.startswith(binding.key, "<leader>") then
        assert(readme:find("`" .. binding.key .. "`", 1, true), "undocumented " .. binding.key)
      end
    end
  end)
end

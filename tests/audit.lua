-- Review preferences and documentation drift separately from behavioral tests.
return function(T)
  local function read(file)
    return table.concat(vim.fn.readfile(T.root .. "/" .. file), "\n")
  end

  T.test("swap recovery available for ordinary files", function()
    T.open("recovery.txt", { "test" })
    assert(vim.bo.swapfile, "swapfile disabled")
  end)
  T.test("unexpected highlighting errors are visible", function()
    T.open("parser.lua", { "local x = 1" })
    local callback
    for _, cmd in ipairs(vim.api.nvim_get_autocmds({ event = "FileType" })) do
      if
        type(cmd.callback) == "function"
        and vim.endswith(debug.getinfo(cmd.callback, "S").source, "/lua/plugins/treesitter.lua")
      then
        callback = cmd.callback
      end
    end
    assert(callback, "missing config FileType callback")
    local start, notify = vim.treesitter.start, vim.notify
    local reported = false
    vim.treesitter.start = function()
      error("fixture-parser-failure")
    end
    vim.notify = function(message, ...)
      if tostring(message):find("fixture-parser-failure", 1, true) then
        reported = true
      end
      return notify(message, ...)
    end
    local ok, err = pcall(callback, { buf = vim.api.nvim_get_current_buf(), match = "lua" })
    vim.treesitter.start, vim.notify = start, notify
    vim.cmd("edit recovery.txt")
    assert(reported or (not ok and tostring(err):find("fixture-parser-failure", 1, true)), "parser failure swallowed")
  end)
  T.test("Conform uses current fallback API", function()
    local source = read("lua/plugins/conform.lua")
    assert(not source:find("lsp_fallback%s*="), "legacy lsp_fallback option in conform.lua")
  end)
  T.test("JS and TS hint settings have a single definition", function()
    local _, count = read("lua/plugins/lsp.lua"):gsub("includeInlayParameterNameHints%s*=", "")
    assert(count <= 1, "duplicate inlay hint definitions")
  end)
  for _, name in ipairs({ "lint", "treesitter", "lsp" }) do
    T.test(name .. " reload does not multiply autocommands", function()
      local path = T.root .. "/lua/plugins/" .. name .. ".lua"
      local spec = dofile(path)
      if name == "lsp" then
        spec = spec[3]
      end
      local function count()
        local total = 0
        for _, command in ipairs(vim.api.nvim_get_autocmds({})) do
          if type(command.callback) == "function" then
            local source = debug.getinfo(command.callback, "S").source
            if vim.endswith(source, "/lua/plugins/" .. name .. ".lua") then
              total = total + 1
            end
          end
        end
        return total
      end
      spec.config()
      local first = count()
      assert(first > 0, "no callbacks found")
      spec.config()
      T.eq(first, count())
    end)
  end
  T.test("plugin notes no longer suggest installing the Markdown renderer", function()
    assert(
      not read("docs/PLUGIN_NOTES.md"):find("### `MeanderingProgrammer/render-markdown.nvim`", 1, true),
      "renderer still listed"
    )
  end)
  T.test("branch review notes use the supported Neovim baseline", function()
    assert(not read("docs/BRANCH_DIFF_REVIEW.md"):find("Neovim 0.11 baseline", 1, true), "older baseline")
  end)
  local readme = read("README.md")
  T.test("README identifies Protobuf formatting through buf_ls", function()
    assert(not readme:match("| Protobuf | [^|]+| %-%- |"), "formatter marked absent")
  end)
  T.test("README distinguishes available hints from custom settings", function()
    assert(
      not readme:find("| Lua | lua_ls | stylua | yes | -- |", 1, true) or readme:find("Configured Inlay Hints", 1, true),
      "Lua server offers inlay hints"
    )
  end)
end

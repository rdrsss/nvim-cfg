return function(T)
  local cases = {
    { "sql", "sq", "vim-dadbod" },
    { "sql", "sq", "vim-dadbod", "x" },
    { "markdown", "mp", "mdkite.nvim" },
    { "markdown", "mr", "mdkite.nvim" },
    { "go", "vr", "nvim-coverage" },
    { "http", "ar" },
  }
  local function binding(key, mode)
    return vim.fn.maparg(" " .. key, mode or "n", false, true)
  end
  for _, loaded in ipairs({ false, true }) do
    if loaded then
      require("lazy").load({ plugins = { "vim-dadbod", "mdkite.nvim", "nvim-coverage" } })
    end
    for i, case in ipairs(cases) do
      local ft, key, plugin, mode = unpack(case)
      local phase = loaded and "loaded" or "cold"
      T.test(phase .. " " .. (mode or "n") .. " " .. key .. " follows the filetype", function()
        T.open(phase .. i .. ".txt", { "fixture" })
        vim.bo.filetype = ft
        if plugin then
          T.eq(loaded, not not require("lazy.core.config").plugins[plugin]._.loaded)
        end
        local original = binding(key, mode)
        assert(original.desc and original.buffer == 1)
        vim.bo.filetype = "text"
        -- Never feed a stale lazy mapping. It can recursively replay itself.
        assert(not binding(key, mode).lhs, "mapping survived change to text")
        vim.bo.filetype = ft
        T.eq(original.desc, binding(key, mode).desc)
      end)
    end
  end
  T.test("cleanup preserves a replacement mapping", function()
    T.open("override.http", { "GET http://localhost/" })
    vim.keymap.set("n", "<leader>ar", "<nop>", { buffer = true, desc = "User override" })
    vim.api.nvim_exec_autocmds("FileType", { buffer = 0 })
    vim.bo.filetype = "text"
    T.eq("User override", binding("ar").desc)
  end)
  T.test("a stale HTTP callback cannot launch curl", function()
    T.open("request.http", { "GET http://127.0.0.1:1/" })
    local send = assert(binding("ar").callback)
    vim.bo.filetype = "text"
    local system, called = vim.system, false
    vim.system = function()
      called = true
      return {
        is_closing = function()
          return true
        end,
      }
    end
    local ok, err = pcall(send)
    vim.system = system
    assert(ok, err)
    assert(not called)
  end)
  T.test("stale SQL callbacks cannot issue a command", function()
    T.open("statement.sql", { "select 1;" })
    local normal, visual = binding("sq"), binding("sq", "x")
    vim.bo.filetype = "text"
    local called = false
    vim.api.nvim_buf_create_user_command(0, "DB", function()
      called = true
    end, { range = true })
    for _, map in ipairs({ normal, visual }) do
      assert(map.callback and (map.callback() or "") == "" and not called)
    end
  end)
end

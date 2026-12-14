return function(T)
  local function press(key)
    local map = vim.fn.maparg(" " .. key, "n", false, true)
    assert(map.desc, "missing hint for " .. key)
    vim.api.nvim_feedkeys(" " .. key, "mx", false)
  end

  T.file("go.mod", { "module example.org/fixture", "", "go 1.21" })
  T.file("other.go", { "package fixture", "", "func OutsideSymbol() {}" })
  vim.lsp.enable("gopls")
  T.open("example.go", {
    "package fixture",
    "",
    "//go:generate echo fixture",
    "func Caller() {",
    "  Middle()",
    "}",
    "",
    "func Middle() {",
    "  if true {",
    "    OutsideSymbol()",
    "  }",
    "}",
  })
  local buf = vim.api.nvim_get_current_buf()
  local win = vim.api.nvim_get_current_win()
  local function source()
    vim.api.nvim_set_current_win(win)
    vim.api.nvim_set_current_buf(buf)
    vim.api.nvim_win_set_cursor(win, { 8, 6 })
  end
  assert(
    vim.wait(15000, function()
      return vim.lsp.get_clients({ name = "gopls", bufnr = buf })[1] ~= nil
    end),
    "gopls did not start"
  )

  T.test("LSP folds start open and close with zc", function()
    source()
    T.eq("expr", vim.wo.foldmethod)
    assert(
      vim.wait(5000, function()
        return vim.fn.foldlevel(10) > 0
      end),
      "no fold ranges"
    )
    T.eq(-1, vim.fn.foldclosed(10))
    vim.api.nvim_win_set_cursor(win, { 10, 4 })
    vim.cmd("normal! zc")
    assert(vim.fn.foldclosed(10) > 0)
    vim.cmd("normal! zR")
  end)

  T.test("winbar tracks symbols and stays out of unrelated buffers", function()
    source()
    local function bar()
      return vim.api.nvim_eval_statusline(vim.wo.winbar, { use_winbar = true }).str
    end
    for line, name in pairs({ [5] = "Caller", [10] = "Middle" }) do
      vim.api.nvim_win_set_cursor(win, { line, 3 })
      assert(
        vim.wait(3000, function()
          vim.api.nvim_exec_autocmds("CursorMoved", {})
          return bar():find(name, 1, true)
        end),
        "missing " .. name .. " in " .. bar()
      )
    end
    vim.cmd("vsplit")
    assert(vim.wo.winbar ~= "")
    T.open("plain.txt", { "text" })
    T.eq("", vim.wo.winbar)
    T.eq("manual", vim.wo.foldmethod)
    vim.cmd("close")
    T.eq("expr", vim.wo.foldmethod)
  end)

  T.test("indent guides render and toggle for one buffer", function()
    source()
    local function visible()
      local ns = vim.api.nvim_get_namespaces().indent_blankline
      return ns and #vim.api.nvim_buf_get_extmarks(buf, ns, 0, -1, {}) > 0
    end
    assert(vim.wait(2000, visible), "no indent guides")
    press("ti")
    assert(not visible())
    press("ti")
    assert(vim.wait(2000, visible))
  end)

  T.test("CodeLens toggles locally and retrieves a Go action", function()
    source()
    local filter = { bufnr = buf }
    assert(not vim.lsp.codelens.is_enabled(filter))
    press("tl")
    assert(vim.lsp.codelens.is_enabled(filter))
    assert(vim.fn.maparg(" cl", "n", false, true).desc)
    assert(
      vim.wait(5000, function()
        return #vim.lsp.codelens.get(filter) > 0
      end),
      "no Go lenses"
    )
    local client = vim.lsp.get_clients({ bufnr = buf, name = "gopls" })[1]
    local select, execute = vim.ui.select, client.exec_cmd
    local command
    vim.ui.select = function(items, _, choose)
      choose(items[1], 1)
    end
    client.exec_cmd = function(_, action)
      command = action
    end
    vim.api.nvim_win_set_cursor(win, { 3, 0 })
    press("cl")
    vim.wait(3000, function()
      return command ~= nil
    end)
    vim.ui.select, client.exec_cmd = select, execute
    assert(command and command.command:find("generate", 1, true), vim.inspect(command))
    press("tl")
    assert(not vim.lsp.codelens.is_enabled(filter))
  end)

  for _, key in ipairs({ "ci", "co" }) do
    local name = key == "ci" and "Caller" or "OutsideSymbol"
    T.test("call hierarchy finds " .. name, function()
      source()
      vim.fn.setqflist({})
      press(key)
      assert(
        vim.wait(5000, function()
          for _, entry in ipairs(vim.fn.getqflist()) do
            if entry.text:find(name, 1, true) then
              return true
            end
          end
        end),
        vim.inspect(vim.fn.getqflist())
      )
      vim.cmd("cclose")
    end)
  end

  T.test("workspace picker finds symbols in another file", function()
    source()
    press("fS")
    local picker = require("telescope.actions.state").get_current_picker(vim.api.nvim_get_current_buf())
    assert(picker, "missing workspace picker")
    picker:set_prompt("OutsideSymbol")
    local found = vim.wait(6000, function()
      local entry = picker.manager and picker.manager:get_entry(1)
      return entry and entry.filename and vim.endswith(entry.filename, "other.go")
    end)
    require("telescope.actions").close(vim.api.nvim_get_current_buf())
    assert(found, "symbol not found in other.go")
  end)

  T.test("detaching another client leaves gopls mappings available", function()
    source()
    vim.api.nvim_exec_autocmds("LspDetach", { group = "config_lsp", buffer = buf, data = { client_id = -1 } })
    T.eq("Go to implementation", vim.fn.maparg("gi", "n", false, true).desc)
    T.eq("Rename", vim.fn.maparg(" rn", "n", false, true).desc)
  end)

  T.test("detaching the last client clears feature keys, breadcrumbs and folds", function()
    source()
    local id = vim.lsp.get_clients({ bufnr = buf, name = "gopls" })[1].id
    vim.keymap.set("n", "gy", "<nop>", { buffer = buf, desc = "User override" })
    vim.lsp.buf_detach_client(buf, id)
    assert(
      vim.wait(2000, function()
        return vim.wo.winbar == "" and vim.wo.foldmethod == "manual"
      end),
      "stale LSP window settings"
    )
    T.eq("User override", vim.fn.maparg("gy", "n", false, true).desc)
    for _, key in ipairs({ "gi", "gd", "K" }) do
      assert(vim.fn.maparg(key, "n", false, true).buffer ~= 1, key)
    end
    for _, key in ipairs({ "ci", "co", "fS", "cl", "tl", "ca", "rn", "d" }) do
      assert(not vim.fn.maparg(" " .. key, "n", false, true).lhs, key)
    end
  end)
end

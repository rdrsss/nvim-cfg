return function(T)
  local function press(key)
    assert(vim.fn.maparg(" " .. key, "n", false, true).desc, "missing hint for " .. key)
    vim.api.nvim_feedkeys(" " .. key, "mx", false)
  end

  T.test("headless startup leaves notifications and the initial buffer alone", function()
    assert(not package.loaded.snacks)
    T.eq("", vim.bo.filetype)
    vim.notify("headless fixture")
    assert(vim.fn.execute("messages"):find("headless fixture", 1, true))
  end)

  -- Run a real TUI on a private pseudo-terminal, including UIEnter and VeryLazy.
  local function startup(file, action)
    local report = T.cwd .. "/report.json"
    vim.fn.delete(report)
    vim.cmd.enew()
    local buf = vim.api.nvim_get_current_buf()
    local args = {
      vim.v.progpath,
      "-i",
      "NONE",
      "-u",
      T.root .. "/tests/init.lua",
      "+lua vim.defer_fn(function() dofile(vim.env.TEST_ROOT .. '/tests/ui.lua') end, 350)",
    }
    if file then
      table.insert(args, file)
    end
    local status
    local job = vim.fn.jobstart(args, {
      term = true,
      env = { DASHBOARD_ACTION = action or "n" },
      on_exit = function(_, code)
        status = code
      end,
    })
    assert(job > 0)
    local done = vim.wait(8000, function()
      return status ~= nil
    end)
    if not done then
      vim.fn.jobstop(job)
    end
    local output = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
    vim.api.nvim_buf_delete(buf, { force = true })
    assert(done and status == 0 and vim.fn.filereadable(report) == 1, output)
    local result = vim.json.decode(vim.fn.readfile(report)[1])
    assert(not result.error, result.error)
    return result
  end

  T.test("empty interactive startup offers a dashboard and a working new file action", function()
    local state = startup()
    T.eq("snacks_dashboard", state.ft)
    assert(state.text:find("Recent projects", 1, true) and state.text:find("Restore session", 1, true), state.text)
    assert(state.new_file)
  end)
  T.test("dashboard opens the command picker using the configured leader mapping", function()
    local state = startup(nil, "c")
    T.eq("TelescopePrompt", state.after)
  end)
  T.test("dashboard restores the session for the startup directory", function()
    T.open("saved.txt", { "saved session" })
    require("config.project").save()
    local state = startup(nil, "s")
    assert(state.file == "saved.txt", vim.inspect(state))
  end)
  T.test("file arguments bypass dashboard and notifications retain dismissed messages", function()
    T.file("input.txt", { "keep my text" })
    local state = startup("input.txt")
    T.eq("keep my text", state.text)
    assert(state.history, "notification history missing")
  end)

  local function picker()
    local buf = vim.api.nvim_get_current_buf()
    local current = require("telescope.actions.state").get_current_picker(buf)
    assert(current, "missing Telescope picker")
    return current, buf
  end
  for _, case in ipairs({ { "fc", "Commands" }, { "fk", "Key Maps" } }) do
    T.test("command discovery opens " .. case[2], function()
      press(case[1])
      local current, buf = picker()
      require("telescope.actions").close(buf)
      T.eq(case[2], current.prompt_title)
    end)
  end

  T.file("first/Makefile", { "all:" })
  T.file("other project/go.mod", { "module example.local/test" })
  T.file("other project/module.txt", { "outside" })
  T.open("first/src/example.txt", { "inside" })
  T.test("recent roots exclude missing files, duplicates and unrelated directories", function()
    local paths =
      { "other project/module.txt", "other project/go.mod", "first/src/example.txt", "input.txt", "missing.txt" }
    for i, path in ipairs(paths) do
      paths[i] = T.cwd .. "/" .. path
    end
    vim.v.oldfiles = paths
    T.eq({ T.cwd .. "/first", T.cwd .. "/other project" }, require("config.project").recent())
  end)
  T.test("project file search and grep use the active root without changing cwd", function()
    for _, key in ipairs({ "pf", "pg" }) do
      press(key)
      local current, buf = picker()
      require("telescope.actions").close(buf)
      T.eq(T.cwd .. "/first", current.cwd)
      T.eq(T.cwd, vim.fn.getcwd())
    end
  end)
  T.test("choosing another project opens its file picker and preserves edits", function()
    vim.api.nvim_set_current_line("unsaved")
    vim.v.oldfiles = { T.cwd .. "/other project/module.txt" }
    press("pp")
    local projects, buf = picker()
    projects:set_prompt("other")
    assert(vim.wait(2000, function()
      local item = projects.manager and projects.manager:get_entry(1)
      return item and item.value == T.cwd .. "/other project"
    end))
    require("telescope.actions").select_default(buf)
    assert(vim.wait(2000, function()
      return vim.bo.filetype == "TelescopePrompt" and vim.api.nvim_get_current_buf() ~= buf
    end))
    local files, prompt = picker()
    require("telescope.actions").close(prompt)
    T.eq(T.cwd .. "/other project", files.cwd)
    T.eq("unsaved", vim.api.nvim_get_current_line())
    T.eq(T.cwd, vim.fn.getcwd())
  end)
end

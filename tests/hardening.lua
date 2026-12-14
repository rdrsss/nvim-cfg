return function(T)
  local project = require("config.project")
  T.test("dotenv buffers skip swap, persistent undo and modelines without affecting ordinary files", function()
    for _, name in ipairs({ ".env", ".env.local", "nested/.env.production" }) do
      T.open(name, { "TOKEN=example", "# vim: set ts=7:" })
      assert(not vim.bo.swapfile and not vim.bo.undofile and not vim.bo.modeline, name)
      assert(vim.bo.tabstop ~= 7)
      vim.api.nvim_set_current_line("TOKEN=updated")
      vim.cmd("silent write")
      assert(vim.fn.filereadable(vim.fn.undofile(vim.fn.expand("%:p"))) == 0)
    end
    T.open("ordinary.txt", { "hello" })
    assert(vim.bo.swapfile and vim.bo.undofile)
  end)
  T.test("new environment buffers also skip swap and undo", function()
    vim.cmd("edit! .env.new")
    assert(not vim.bo.swapfile and not vim.bo.undofile)
  end)
  for _, target in ipairs({ ".env", ".env.local", "result.dbout" }) do
    T.test("symlink to " .. target .. " keeps private data out of undo", function()
      local path = T.cwd .. "/secrets/" .. target
      local alias = T.cwd .. "/alias-" .. target:gsub("%.", "_") .. ".txt"
      T.file(path, { "TOKEN=fixture", "# vim: set ts=7:" })
      assert(vim.uv.fs_symlink(path, alias))
      vim.cmd.edit(alias)
      vim.api.nvim_set_current_line("TOKEN=changed")
      vim.cmd("silent write")
      T.eq(0, vim.fn.filereadable(vim.fn.undofile(alias)))
      assert(not vim.bo.modeline and vim.bo.tabstop ~= 7 and not vim.bo.swapfile and not vim.bo.undofile)
    end)
  end
  T.test("write through an alias created after opening the buffer", function()
    vim.cmd("edit! pending.txt")
    T.file("secret/.env", { "TOKEN=old" })
    assert(vim.uv.fs_symlink(T.cwd .. "/secret/.env", "pending.txt"))
    vim.api.nvim_set_current_line("TOKEN=fixture")
    vim.cmd("silent write!")
    assert(not vim.bo.undofile and not vim.bo.swapfile)
    T.eq(0, vim.fn.filereadable(vim.fn.undofile(vim.fn.expand("%:p"))))
  end)
  T.test("database connection storage is private when the UI loads", function()
    require("lazy").load({ plugins = { "vim-dadbod-ui" } })
    T.eq("rwx------", vim.fn.getfperm(vim.g.db_ui_save_location))
  end)
  T.test("missing curl leaves the source open and reports the dependency", function()
    T.open("sample.http", { "GET http://127.0.0.1:1" })
    local path, buf = vim.env.PATH, vim.api.nvim_get_current_buf()
    vim.env.PATH = T.cwd
    local ok, err = pcall(require("config.http").send)
    vim.env.PATH = path
    assert(ok, err)
    T.eq(buf, vim.api.nvim_get_current_buf())
    assert(vim.fn.execute("messages"):find("Missing curl", 1, true))
  end)
  T.test("a failed command launch permits another project command", function()
    local ok = pcall(project.execute, { T.cwd .. "/missing" }, T.cwd)
    assert(ok and vim.fn.execute("messages"):find("missing", 1, true))
    project.execute({ "echo", "recovered" }, T.cwd)
    assert(vim.wait(2000, function()
      return (vim.fn.getqflist()[1] or {}).text == "recovered"
    end))
  end)
  T.test("missing shell does not leave a broken project terminal", function()
    local shell, win = vim.o.shell, vim.api.nvim_get_current_win()
    vim.o.shell = T.cwd .. "/missing-shell"
    local ok = pcall(project.terminal)
    vim.o.shell = shell
    assert(ok and vim.api.nvim_get_current_win() == win)
    assert(vim.fn.execute("messages"):find("missing-shell", 1, true))
  end)
  T.test("separate roots retain their own environment, sessions, commands and shells", function()
    vim.o.shell = "/bin/sh"
    local jobs = {}
    for _, name in ipairs({ "one", "two" }) do
      T.file(name .. "/Makefile", { "run:", '\t@echo "$$PROJECT_ID"' })
      T.file(name .. "/.env", { "PROJECT_ID=" .. name })
      T.open(name .. "/source.txt", { name })
      project.toggle_env()
      project.save()
      project.terminal()
      vim.cmd.stopinsert()
      jobs[name] = vim.b.terminal_job_id
      project.terminal()
    end
    assert(jobs.one ~= jobs.two)
    for _, name in ipairs({ "two", "one" }) do
      T.open(name .. "/other.txt", { "other" })
      project.restore()
      T.eq(name, vim.api.nvim_get_current_line())
      T.eq(name, project.env().PROJECT_ID)
      project.run("run")
      assert(vim.wait(4000, function()
        return (vim.fn.getqflist()[1] or {}).text == name
      end))
      project.terminal()
      vim.cmd.stopinsert()
      T.eq(jobs[name], vim.b.terminal_job_id)
      project.terminal()
      vim.fn.jobstop(jobs[name])
    end
  end)
end

return function(T)
  local project = require("config.project")
  for _, command in ipairs({ "saveas .env.local", "file results.dbout", "write .env" }) do
    T.test("private buffer on " .. command, function()
      vim.cmd("enew!")
      vim.api.nvim_set_current_line("TOKEN=fake")
      vim.cmd("silent " .. command)
      local path = command:match(" (.*)")
      T.eq(0, vim.fn.filereadable(vim.fn.undofile(vim.fn.fnamemodify(path, ":p"))))
      assert(not vim.bo.swapfile and not vim.bo.undofile and not vim.bo.modeline)
      vim.cmd("bwipeout!")
    end)
  end

  local root = T.cwd .. "/app"
  local outside = T.cwd .. "/app-other"
  T.file(root .. "/.env", { "NVIM_ISOLATION_TEST=fixture" })
  T.file(root .. "/Makefile", { "all:" })
  T.open(root .. "/src/main.txt", { "source" })
  vim.api.nvim_set_current_dir(root)
  project.toggle_env()
  T.test("project values stay available inside the root", function()
    T.eq("fixture", project.env().NVIM_ISOLATION_TEST)
  end)
  T.file(outside .. "/other.http", { "GET http://localhost", "X: {{NVIM_ISOLATION_TEST}}" })
  assert(vim.uv.fs_symlink(outside, root .. "/link"))
  for _, path in ipairs({ outside, root .. "/link" }) do
    T.test("HTTP rejects out-of-project placeholders in " .. vim.fs.basename(path), function()
      vim.cmd.edit(path .. "/other.http")
      local config = require("config.http").request(vim.api.nvim_buf_get_lines(0, 0, -1, false), 1, project.env() or {})
      assert(not config, "expanded a private variable")
      assert(not project.env(root))
      vim.cmd("bwipeout!")
    end)
  end
  T.test("markerless sibling test cannot inherit cwd dotenv", function()
    T.need("pytest")
    T.open(outside .. "/test_other.py", {
      "def test_other():",
      "    import os, pathlib",
      "    pathlib.Path(__file__).with_suffix('.txt').write_text(str(os.getenv('NVIM_ISOLATION_TEST') == 'fixture'))",
    })
    vim.api.nvim_win_set_cursor(0, { 2, 0 })
    local before = vim.fn.getqflist({ id = 0 }).id
    vim.api.nvim_feedkeys(" bn", "mx", false)
    assert(vim.wait(15000, function()
      return vim.fn.getqflist({ id = 0 }).id ~= before
    end))
    T.eq({ "False" }, vim.fn.readfile(outside .. "/test_other.txt"))
  end)
  T.test("repeating a sibling test from the dotenv project keeps secrets isolated", function()
    vim.cmd.edit(root .. "/src/main.txt")
    local marker = outside .. "/test_other.txt"
    vim.fn.delete(marker)
    local before = vim.fn.getqflist({ id = 0 }).id
    vim.api.nvim_feedkeys(" bl", "mx", false)
    assert(vim.wait(15000, function()
      return vim.fn.getqflist({ id = 0 }).id ~= before
    end))
    T.eq({ "False" }, vim.fn.readfile(marker))
  end)
  vim.api.nvim_set_current_dir(T.cwd)
  T.test("cancelling a command stops its children", function()
    project.execute({ "sh", "-c", "(sleep 0.8; echo done > child) & echo parent > started; wait" }, T.cwd)
    assert(vim.wait(3000, function()
      return vim.fn.filereadable("started") == 1
    end))
    project.stop()
    assert(not vim.wait(1500, function()
      return vim.fn.filereadable("child") == 1
    end), "child kept running")
  end)

  T.test("a cancelled command exiting zero never runs its success callback", function()
    local success = false
    local before = vim.fn.getqflist({ id = 0 }).id
    project.execute({ "sh", "-c", [[trap 'exit 0' TERM; echo ready > armed; sleep 10; exit 0]] }, T.cwd, {
      on_success = function()
        success = true
      end,
    })
    assert(vim.wait(3000, function()
      return vim.fn.filereadable("armed") == 1
    end))
    project.stop()
    assert(vim.wait(3000, function()
      return vim.fn.getqflist({ id = 0 }).id ~= before
    end))
    assert(not success, "cancelled command reported success")
  end)

  local buffers = {}
  for _, name in ipairs({ "a", "b" }) do
    T.file(name .. "/go.mod", { "module example.org/" .. name })
    T.file(name .. "/coverage.out", { "mode: set", "example.org/" .. name .. "/file.go:2.1,2.10 1 1" })
    T.open(name .. "/file.go", { "package main", "func f() {}" })
    buffers[name] = vim.api.nvim_get_current_buf()
  end
  local function signs(name)
    return #vim.fn.sign_getplaced(buffers[name], { group = "coverage" })[1].signs
  end
  T.test("coverage selects the matching module with duplicate names", function()
    vim.cmd("Coverage")
    assert(
      vim.wait(1000, function()
        return signs("b") == 1
      end),
      "missing sign in b"
    )
    T.eq(0, signs("a"))
  end)
  T.test("coverage never falls back to a different module", function()
    vim.cmd("CoverageClear")
    T.open("b/unique.go", { "package main" })
    vim.api.nvim_buf_delete(buffers.b, { force = true })
    vim.cmd("Coverage")
    T.eq(0, signs("a"))
  end)
end

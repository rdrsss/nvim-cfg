return function(T)
  local function press(key)
    assert(vim.fn.maparg(" " .. key, "n", false, true).desc, "missing " .. key)
    vim.api.nvim_feedkeys(" " .. key, "mx", false)
  end
  T.test("interactive tests are lazy and discoverable", function()
    assert(not package.loaded.neotest)
    T.eq(2, vim.fn.exists(":Neotest"))
    for _, key in ipairs({ "Ts", "Tn", "Tf", "To", "Td", "Tl", "Tx", "Tj", "Tk", "Tr" }) do
      assert(vim.fn.maparg(" " .. key, "n", false, true).desc, key)
    end
  end)
  -- The state consumer counts streamed Go results before output is final.
  -- Observe completion separately so the next keypress cannot race the runner.
  local finished = false
  local spec = require("lazy.core.config").plugins.neotest
  local options = spec.opts
  spec.opts = function(...)
    local opts = options(...)
    opts.consumers.fixture = function(client)
      client.listeners.results = function(_, _, partial)
        if not partial then
          finished = true
        end
      end
    end
    return opts
  end
  local function run(key)
    finished = false
    press(key)
    assert(
      vim.wait(45000, function()
        return finished
      end),
      "no final results for " .. key
    )
  end

  local go = T.cwd .. "/go"
  T.file(go .. "/go.mod", { "module example.org/interactive", "go 1.21" })
  T.file(go .. "/sample.go", { "package sample", "func One() int { return 1 }", "func Two() int { return 2 }" })
  local py = T.cwd .. "/python"
  T.file(py .. "/pytest.ini", { "[pytest]" })
  for _, case in ipairs({
    {
      go,
      "sample_test.go",
      3,
      4,
      6,
      {
        "package sample",
        'import ("testing"; "os")',
        "func TestPass(t *testing.T) {",
        '  os.WriteFile("passed", []byte("ok"), 0600)',
        "}",
        "func TestFail(t *testing.T) {",
        '  if One() == 1 { t.Fatal("broken fixture") }',
        "}",
      },
    },
    {
      py,
      "test_sample.py",
      1,
      2,
      4,
      {
        "def test_pass():",
        '    open("passed", "w").close()',
        "",
        "def test_fail():",
        '    assert False, "broken fixture"',
      },
    },
  }) do
    local dir, name, pass, breakpoint, fail, lines = unpack(case)
    vim.api.nvim_set_current_dir(dir)
    T.open(name, lines)
    local buf = vim.api.nvim_get_current_buf()
    local function counts()
      local state = require("neotest").state
      for _, id in ipairs(state.adapter_ids()) do
        local counts = state.status_counts(id, { buffer = buf })
        if counts and counts.total > 0 then
          return counts
        end
      end
      return {}
    end
    local function wait_for(key, value)
      assert(
        vim.wait(45000, function()
          local c = counts()
          return c[key] == value and c.running == 0
        end, 50),
        key .. "=" .. value .. vim.inspect(counts()) .. vim.fn.execute("messages")
      )
    end
    T.test(name .. " discovery, individual run, results and failed-only rerun", function()
      press("Ts")
      wait_for("total", 2)
      assert(
        vim.wait(2000, function()
          return vim.fn.bufwinid("Neotest Summary") ~= -1
        end),
        vim.fn.execute("ls!")
      )
      press("Ts")
      vim.api.nvim_set_current_buf(buf)
      vim.api.nvim_win_set_cursor(0, { pass, 0 })
      run("Tn")
      wait_for("passed", 1)
      T.eq(0, counts().failed)
      T.eq(1, vim.fn.filereadable("passed"))
      vim.fn.delete("passed")
      vim.api.nvim_win_set_cursor(0, { fail, 0 })
      run("Tl")
      assert(
        vim.wait(10000, function()
          return vim.fn.filereadable("passed") == 1 and counts().running == 0
        end),
        "repeat did not run the previous test"
      )
      vim.api.nvim_win_set_cursor(0, { pass, 0 })
      run("Tf")
      wait_for("failed", 1)
      press("Tj")
      assert(vim.wait(2000, function()
        return vim.fn.line(".") == fail
      end))
      press("To")
      -- Neotest renders asynchronously in a terminal float. Always close
      -- the float before DAP starts, even if its contents are wrong.
      local output
      local found = vim.wait(5000, function()
        for _, win in ipairs(vim.api.nvim_list_wins()) do
          local b = vim.api.nvim_win_get_buf(win)
          if vim.bo[b].filetype == "neotest-output" then
            output = win
            return table.concat(vim.api.nvim_buf_get_lines(b, 0, -1, false)):find("broken fixture", 1, true) ~= nil
          end
        end
      end)
      if output and vim.api.nvim_win_is_valid(output) then
        vim.api.nvim_win_close(output, true)
      end
      assert(found, "no failure output " .. vim.fn.execute("messages"))
      vim.fn.delete("passed")
      vim.api.nvim_set_current_buf(buf)
      vim.api.nvim_buf_set_lines(
        buf,
        fail,
        fail + 1,
        false,
        { dir == go and "  if One() != 1 { t.Fatal() }" or "    assert True" }
      )
      vim.b.disable_autoformat = true
      vim.cmd("silent write")
      run("Tr")
      wait_for("passed", 2)
      T.eq(0, counts().failed)
      T.eq(0, vim.fn.filereadable("passed"))
    end)
    T.test(name .. " nearest test stops and resumes under DAP", function()
      vim.api.nvim_set_current_buf(buf)
      vim.api.nvim_win_set_cursor(0, { breakpoint, 0 })
      press("Db")
      press("Td")
      local dap = require("dap")
      local stopped = vim.wait(45000, function()
        local s = dap.session()
        return s and s.current_frame and s.current_frame.line == breakpoint
      end, 50)
      if not stopped then
        dap.terminate()
      end
      dap.clear_breakpoints()
      assert(stopped, vim.fn.execute("messages"))
      dap.continue()
      assert(vim.wait(8000, function()
        return not dap.session()
      end))
      assert(vim.wait(3000, function()
        return counts().running == 0
      end))
    end)
  end
  T.test("empty Go failure output falls back to the same run's file report", function()
    local client = { listeners = {} }
    require("neotest.config").consumers.failures(client)
    T.file("empty.log", {})
    T.file("detail.log", { "test output" })
    T.file("suite.log", { "file output" })
    local results = {
      ["sample.go"] = { status = "failed", output = "suite.log" },
      ["sample.go::Empty"] = { status = "failed", output = "empty.log" },
      ["sample.go::Detail"] = { status = "failed", output = "detail.log" },
      ["other.go::Empty"] = { status = "failed", output = "empty.log" },
    }
    client.listeners.results("go", results, true)
    T.eq("empty.log", results["sample.go::Empty"].output)
    client.listeners.results("go", results, false)
    T.eq("suite.log", results["sample.go::Empty"].output)
    T.eq("detail.log", results["sample.go::Detail"].output)
    T.eq("empty.log", results["other.go::Empty"].output)
  end)
  T.test("nested failures rerun the most specific failed test", function()
    local function position(id)
      return { id = id, type = "test" }
    end
    local tree = require("neotest.types").Tree.from_list({
      { id = "file", type = "file" },
      { position("parent"), position("child") },
      { position("other"), position("passing") },
    }, function(pos)
      return pos.id
    end)
    local runs = {}
    local client = {
      listeners = {},
      get_position = function()
        return tree, "fixture"
      end,
      get_results = function()
        return {
          parent = { status = "failed" },
          child = { status = "failed" },
          other = { status = "failed" },
          passing = { status = "passed" },
        }
      end,
      run_tree = function(_, node)
        table.insert(runs, node:data().id)
      end,
    }
    require("neotest.config").consumers.failures(client).rerun()
    T.eq({ "child", "other" }, runs)
  end)
  T.test("Go coverage runs the suite and displays fresh signs", function()
    vim.api.nvim_set_current_dir(T.cwd)
    -- Keep coverage independent of the intentional failure in the rerun test.
    T.file("coverage/go.mod", { "module example.org/coverage", "go 1.21" })
    T.file("coverage/sample_test.go", { "package sample", 'import "testing"', "func TestOne(t *testing.T) { One() }" })
    T.open("coverage/sample.go", vim.fn.readfile("go/sample.go"))
    local buf = vim.api.nvim_get_current_buf()
    press("vr")
    assert(
      vim.wait(30000, function()
        return #vim.fn.sign_getplaced(buf, { group = "coverage" })[1].signs == 2
      end),
      vim.fn.execute("messages")
    )
    T.eq(T.cwd, vim.fn.getcwd())
    T.eq(0, vim.fn.filereadable("coverage.out"))
    T.eq(1, vim.fn.filereadable("coverage/coverage.out"))
    T.eq("coverage_covered", vim.fn.sign_getplaced(buf, { group = "coverage" })[1].signs[1].name)
  end)
end

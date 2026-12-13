return function(T)
  -- Keep test yanks out of the system clipboard.
  vim.opt.clipboard = ""
  local function keys(seq)
    vim.api.nvim_feedkeys(seq, "mx", false)
  end
  local function mapped(key)
    assert(vim.fn.maparg(key, "n", false, true).desc, "missing mapping: " .. key)
    keys(key)
  end
  T.test("select structural objects and navigate functions", function()
    T.open(
      "functions.lua",
      { "local function first(a, b)", "  return a + b", "end", "", "local function second()", "end" }
    )
    for _, key in ipairs({ "af", "if", "ac", "ic", "aa", "ia" }) do
      for _, mode in ipairs({ "x", "o" }) do
        assert(vim.fn.maparg(key, mode, false, true).desc, key)
      end
    end
    keys("gg0yif")
    T.eq("return a + b", vim.trim(vim.fn.getreg('"')))
    keys("gg0]m")
    T.eq(5, vim.fn.line("."))
    keys("[m")
    T.eq(1, vim.fn.line("."))
    keys("0f(lyia")
    T.eq("a", vim.fn.getreg('"'))
  end)
  T.test("add, change and remove surrounds", function()
    T.open("word.txt", { "word" })
    assert(vim.fn.maparg("ys", "n", false, true).desc, "missing surround")
    keys("ysiw)")
    T.eq("(word)", vim.api.nvim_get_current_line())
    keys("cs)]")
    T.eq("[word]", vim.api.nvim_get_current_line())
    keys("ds]")
    T.eq("word", vim.api.nvim_get_current_line())
  end)
  T.test("format toggle is local, reversible and preserves manual formatting", function()
    T.need("stylua")
    T.open("toggle.lua", { "local x=1" })
    mapped(" tf")
    vim.cmd("silent write")
    T.eq({ "local x=1" }, vim.fn.readfile("toggle.lua"))
    mapped(" cf")
    assert(vim.wait(2000, function()
      return vim.api.nvim_get_current_line() == "local x = 1"
    end))
    T.open("other.lua", { "local y=2" })
    vim.cmd("silent write")
    T.eq({ "local y = 2" }, vim.fn.readfile("other.lua"))
    vim.cmd("buffer toggle.lua")
    vim.api.nvim_set_current_line("local x=3")
    mapped(" tf")
    vim.cmd("silent write")
    T.eq({ "local x = 3" }, vim.fn.readfile("toggle.lua"))
  end)
  for _, case in ipairs({
    { "bad.py", "ruff", "import os", "pass", "F401" },
    { "bad.sh", "shellcheck", "echo $foo", 'echo "$foo"', "2086" },
  }) do
    local file, tool, bad, good, code = unpack(case)
    T.test(tool .. " lints unsaved edits", function()
      T.need(tool)
      local lines = tool == "shellcheck" and { "#!/bin/bash", bad } or { bad }
      T.open(file, lines)
      local function found()
        local ns = require("lint").get_namespace(tool)
        if not ns then
          return false
        end
        for _, d in ipairs(vim.diagnostic.get(0, { namespace = ns })) do
          if tostring(d.code) == code then
            return true
          end
        end
        return false
      end
      assert(vim.wait(3000, found), "missing " .. code)
      vim.api.nvim_buf_set_lines(0, -2, -1, false, { good })
      vim.api.nvim_exec_autocmds("InsertLeave", { buffer = 0 })
      assert(
        vim.wait(3000, function()
          return not found()
        end),
        "stale " .. code
      )
      T.eq(lines, vim.fn.readfile(file))
      vim.cmd("bwipeout!")
    end)
  end
  T.test("error jumps skip warnings and diagnostic lists respect scope", function()
    local ns = vim.api.nvim_create_namespace("phase2")
    T.open("one.txt", { "a" })
    vim.diagnostic.set(ns, 0, { { lnum = 0, col = 0, message = "other" } })
    T.open("two.txt", { "a", "b", "c", "d" })
    vim.diagnostic.set(ns, 0, {
      { lnum = 0, col = 0, message = "first", severity = 1 },
      { lnum = 1, col = 0, message = "warning", severity = 2 },
      { lnum = 3, col = 0, message = "last", severity = 1 },
    })
    mapped("]e")
    T.eq(4, vim.fn.line("."))
    mapped("[e")
    T.eq(1, vim.fn.line("."))
    mapped(" xl")
    vim.cmd("lclose")
    T.eq(3, #vim.fn.getloclist(0))
    mapped(" xq")
    vim.cmd("cclose")
    T.eq(4, #vim.fn.getqflist())
  end)
end

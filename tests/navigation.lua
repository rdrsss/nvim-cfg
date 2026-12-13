return function(T)
  local function keys(seq)
    vim.api.nvim_feedkeys(seq, "mx", false)
  end

  T.test("Flash jumps to a unique target without taking native motions", function()
    T.open("jump.txt", { "start", "target z" })
    assert(vim.fn.maparg(" j", "n", false, true).desc)
    keys(" jz")
    T.eq({ 2, 7 }, vim.api.nvim_win_get_cursor(0))
    for _, key in ipairs({ "s", "f", "t", ";", "," }) do
      T.eq("", vim.fn.maparg(key, "n"))
    end
  end)

  T.test("context shows the offscreen function and toggles off and on", function()
    local lines = { "local function outer()" }
    vim.list_extend(lines, vim.fn["repeat"]({ "  print(1)" }, 70))
    table.insert(lines, "end")
    T.open("nested.lua", lines)
    assert(vim.fn.maparg(" tc", "n", false, true).desc)
    keys("50Gzz")
    vim.cmd("redraw")
    vim.api.nvim_exec_autocmds("CursorMoved", {})
    local function header()
      for _, win in ipairs(vim.api.nvim_list_wins()) do
        if vim.api.nvim_win_get_config(win).relative ~= "" then
          local buf = vim.api.nvim_win_get_buf(win)
          if vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] == lines[1] then
            return true
          end
        end
      end
    end
    assert(vim.wait(2000, header), "missing context header")
    keys(" tc")
    assert(
      vim.wait(1000, function()
        return not require("treesitter-context").enabled() and not header()
      end),
      "context still visible"
    )
    keys(" tc")
    assert(require("treesitter-context").enabled())
  end)

  for _, ext in ipairs({ "html", "jsx", "tsx" }) do
    T.test("closing tags in ." .. ext, function()
      T.open("component." .. ext, { "" })
      keys("i<section>text\027")
      T.eq("<section>text</section>", vim.api.nvim_get_current_line())
      keys("o<br/>\027")
      T.eq("<br/>", vim.trim(vim.api.nvim_get_current_line()))
    end)
  end

  T.test("ordinary TypeScript keeps its native greater-than key", function()
    T.open("comparison.ts", { "" })
    T.eq("", vim.fn.maparg(">", "i"))
  end)

  T.test("project replacement previews and changes only matched files", function()
    local root = T.cwd .. "/sample project"
    T.file(root .. "/package.json", { "{}" })
    T.file(root .. "/one.txt", { "needle" })
    T.file(root .. "/sub/two.txt", { "needle" })
    T.file("outside.txt", { "needle" })
    T.open(root .. "/sub/current.txt", { "unrelated" })
    assert(vim.fn.maparg(" fR", "n", false, true).desc)
    keys(" fR")
    local inst = require("grug-far").get_instance()
    inst:when_ready(function()
      inst:update_input_values({ search = "needle", replacement = "updated" }, false)
    end)
    assert(
      vim.wait(5000, function()
        local info = inst:get_status_info()
        return info.stats and info.stats.files == 2
      end),
      "expected two results: " .. vim.inspect(inst:get_status_info())
    )
    T.eq("needle", vim.fn.readfile(root .. "/one.txt")[1])
    vim.cmd("stopinsert")
    assert(vim.fn.maparg(" Rr", "n", false, true).desc, "replace hint missing")
    assert(not vim.fn.maparg(" r", "n", false, true).lhs, "replace overlaps rename")
    keys(" Rr")
    assert(
      vim.wait(5000, function()
        return vim.fn.readfile(root .. "/one.txt")[1] == "updated"
          and vim.fn.readfile(root .. "/sub/two.txt")[1] == "updated"
      end),
      "replacement failed"
    )
    T.eq("needle", vim.fn.readfile("outside.txt")[1])
    inst:close()
    T.eq(T.cwd, vim.fn.getcwd())
  end)
end

return function(T)
  local function press(key)
    assert(vim.fn.maparg(" " .. key, "n", false, true).desc, "missing " .. key)
    vim.api.nvim_feedkeys(" " .. key, "mx", false)
  end
  local function task(key)
    local before = vim.fn.getqflist({ id = 0 }).id
    press(key)
    assert(
      vim.wait(30000, function()
        return vim.fn.getqflist({ id = 0 }).id ~= before
      end, 50),
      "no quickfix output"
    )
    vim.cmd("cclose")
    return vim.fn.getqflist()
  end
  local root = T.cwd .. "/sample project"
  vim.fn.mkdir(root .. "/.git", "p")
  T.file(root .. "/Makefile", {
    "build:",
    "\t@echo 'src/main.c:2:3: error: fixture' >&2",
    "\t@exit 1",
    "test:",
    "\t@echo suite-ok",
    "run:",
    "\t@echo run-ok",
  })
  T.test("nested project build navigates relative errors without changing cwd", function()
    T.open(root .. "/src/main.c", { "int main() {", "  return 0;", "}" })
    local items = task("bb")
    local error = assert(
      vim.tbl_filter(function(item)
        return item.valid == 1
      end, items)[1],
      "no build location"
    )
    T.eq(root .. "/src/main.c", vim.api.nvim_buf_get_name(error.bufnr))
    T.eq(2, error.lnum)
    T.eq(3, error.col)
    T.eq(T.cwd, vim.fn.getcwd())
  end)
  T.test("project test and run targets leave output in quickfix", function()
    T.eq("suite-ok", task("bt")[1].text)
    T.eq("run-ok", task("br")[1].text)
    press("bq")
    T.eq("quickfix", vim.bo.buftype)
    vim.cmd("cclose")
  end)
  T.test("nearest project and explicit overrides take precedence", function()
    T.file(root .. "/sub/Makefile", { "build:", "\t@echo nested" })
    T.open(root .. "/sub/source.txt", { "nested" })
    T.eq("nested", task("bb")[1].text)
    local commands = require("config.project").commands
    commands[root .. "/sub"] = { build = { "printf", "override" } }
    T.eq("override", task("bb")[1].text)
    commands[root .. "/sub"] = nil
  end)
  T.test("stop releases the runner for the next command", function()
    local commands = require("config.project").commands
    commands[root] = { run = { "sleep", "30" } }
    T.open(root .. "/idle.txt", { "idle" })
    press("br")
    local before = vim.fn.getqflist({ id = 0 }).id
    press("bc")
    assert(
      vim.wait(2000, function()
        return vim.fn.getqflist({ id = 0 }).id ~= before
      end),
      "job did not stop"
    )
    vim.cmd("cclose")
    commands[root] = nil
    T.eq("run-ok", task("br")[1].text)
  end)
  T.test("project session restores splits and refuses to replace unsaved work", function()
    T.open(root .. "/first.txt", { "first" })
    vim.cmd.vsplit()
    T.open(root .. "/second.txt", { "second" })
    press("ps")
    vim.cmd("only")
    vim.api.nvim_set_current_line("unsaved")
    press("pr")
    T.eq("unsaved", vim.api.nvim_get_current_line())
    T.eq(1, vim.fn.winnr("$"))
    vim.cmd("edit!")
    press("pr")
    T.eq(2, vim.fn.winnr("$"))
    T.eq("second.txt", vim.fn.expand("%:t"))
    assert(vim.fn.bufwinid(root .. "/first.txt") ~= -1)
    vim.cmd("only")
  end)
  T.test("LuaSnip loads the friendly-snippets library", function()
    T.open(root .. "/module.lua", { "req" })
    vim.api.nvim_exec_autocmds("InsertEnter", {})
    assert(
      vim.wait(2000, function()
        for _, s in ipairs(require("luasnip").get_snippets("lua")) do
          if s.trigger == "req" then
            return true
          end
        end
      end),
      "missing req snippet"
    )
  end)
  T.test("pytest executable and failure locations reach quickfix", function()
    T.need("pytest")
    vim.api.nvim_set_current_dir(root)
    T.file("pytest.ini", { "[pytest]" })
    T.open("test_sample.py", { "def test_failure():", "    assert False" })
    vim.api.nvim_win_set_cursor(0, { 2, 0 })
    local out = task("bn")
    assert(
      vim.tbl_contains(out, function(item)
        return item.lnum == 2 and vim.fn.bufname(item.bufnr):find("test_sample.py", 1, true)
      end, { predicate = true }),
      vim.inspect(out)
    )
  end)
  T.test("nearest, last, file and suite run against a real Go module", function()
    T.need("go")
    vim.api.nvim_set_current_dir(root)
    T.file("go.mod", { "module example.org/fixture", "go 1.21" })
    T.open("unit_test.go", {
      "package fixture",
      'import "testing"',
      "func TestOne(t *testing.T) {}",
      'func TestTwo(t *testing.T) { t.Error("fixture failure") }',
    })
    vim.api.nvim_win_set_cursor(0, { 3, 0 })
    for _, key in ipairs({ "bn", "bl" }) do
      local out = task(key)
      assert(vim.g["test#last_command"]:find("TestOne"), "wrong test selected")
      assert(out[1].text:find("ok"), vim.inspect(out))
    end
    for _, key in ipairs({ "bf", "bs" }) do
      local out = task(key)
      assert(
        vim.tbl_contains(out, function(item)
          return item.lnum == 4 and item.text:find("fixture failure") ~= nil
        end, { predicate = true }),
        vim.inspect(out)
      )
    end
  end)
end

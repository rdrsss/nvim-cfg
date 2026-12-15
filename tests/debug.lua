return function(T)
  T.test("debug commands and breakpoint shortcuts", function()
    assert(vim.fn.exists(":DapContinue") == 2, "no DAP commands")
    T.open("debug.txt", { "here" })
    for _, key in ipairs({ "Db", "Dc", "Do", "Di", "Du", "Dt", "Dr", "Ds", "Df", "Dh" }) do
      assert(vim.fn.maparg(" " .. key, "n", false, true).desc, key)
    end
    vim.api.nvim_feedkeys(" Db", "mx", false)
    local bp = require("dap.breakpoints")
    local buf = vim.api.nvim_get_current_buf()
    T.eq(1, bp.get(buf)[buf][1].line)
    vim.api.nvim_feedkeys(" Db", "mx", false)
    T.eq(0, #(bp.get(buf)[buf] or {}))
  end)

  T.test("conditional breakpoint and quickfix listing", function()
    local input = vim.ui.input
    vim.ui.input = function(_, callback)
      callback("value == 1")
    end
    vim.api.nvim_feedkeys(" DB", "mx", false)
    vim.ui.input = input
    local buf = vim.api.nvim_get_current_buf()
    T.eq("value == 1", require("dap.breakpoints").get(buf)[buf][1].condition)
    vim.api.nvim_feedkeys(" Dl", "mx", false)
    T.eq(buf, vim.fn.getqflist()[1].bufnr)
    vim.cmd("cclose")
    require("dap").clear_breakpoints()
    assert(vim.fn.maparg(" DC", "n", false, true).desc)
  end)

  T.test("debug adapter executables are available", function()
    for _, tool in ipairs({
      require("dap").adapters.lldb.command,
      "debugpy-adapter",
      "js-debug-adapter",
      "dlv",
      "node",
      "python3",
    }) do
      T.need(tool)
    end
    if vim.fn.has("mac") == 1 then
      T.eq(0, vim.system({ "xcrun", "--find", "lldb-dap" }):wait(5000).code)
    else
      T.eq("lldb-dap", require("dap").adapters.lldb.command)
    end
  end)
  T.file("go.mod", { "module example.org/debug", "go 1.21" })
  local cases = {
    { "py", 2, { "value = 1", "value += 2", "value += 1", "print(value)" } },
    { "js", 2, { "let value = 1;", "value += 2;", "console.log(value);" } },
    { "ts", 2, { "let value: number = 1;", "value += 2;", "console.log(value);" } },
    { "cpp", 3, { "int main() {", "  int value = 1;", "  value += 2;", "  return value == 3 ? 0 : 1;", "}" } },
    { "rs", 3, { "fn main() {", "  let mut value = 1;", "  value += 2;", '  println!("{}", value);', "}" } },
    {
      "zig",
      3,
      { "pub fn main() void {", "  var value: u32 = 1;", "  value += 2;", "  if (value != 3) unreachable;", "}" },
    },
    { "c", 3, { "int main(void) {", "  int value = 1;", "  value += 2;", "  return value == 3 ? 0 : 1;", "}" } },
    { "go", 4, { "package main", "func main() {", "  value := 1", "  value += 2", "  println(value)", "}" } },
  }
  for _, case in ipairs(cases) do
    local ext, line, lines = unpack(case)
    T.test("breakpoint and resume in ." .. ext, function()
      assert(vim.fn.exists(":DapContinue") == 2, "no DAP commands")
      local file = "main." .. ext
      local dir = T.cwd .. "/" .. ext
      T.open(dir .. "/" .. file, lines)
      local dap = require("dap")
      local config = vim.deepcopy(assert(dap.configurations[vim.bo.ft], vim.bo.ft)[1])
      if config.type == "lldb" then
        config.program = dir .. "/main"
        local compile = {
          c = { "cc", "-O0", "-g", file, "-o", "main" },
          cpp = { "c++", "-O0", "-g", file, "-o", "main" },
          rs = { "rustc", "-g", file, "-o", "main" },
          zig = { "zig", "build-exe", file, "-O", "Debug", "-femit-bin=main" },
        }
        local result = vim.system(compile[ext], { cwd = dir }):wait(60000)
        assert(result.code == 0, result.stderr)
      end
      vim.api.nvim_win_set_cursor(0, { line, 0 })
      dap.toggle_breakpoint()
      dap.run(config)
      local stopped = vim.wait(25000, function()
        local s = dap.session()
        return s and s.stopped_thread_id and s.current_frame and s.current_frame.line == line
      end, 40)
      if not stopped then
        dap.terminate()
        error("did not stop at " .. file .. ":" .. line)
      end
      if ext == "py" then
        vim.api.nvim_feedkeys(" Do", "mx", false)
        assert(
          vim.wait(5000, function()
            local s = dap.session()
            return s and s.current_frame and s.current_frame.line == line + 1
          end, 40),
          "step over failed"
        )
        vim.api.nvim_win_set_cursor(0, { 4, 0 })
        vim.api.nvim_feedkeys(" DC", "mx", false)
        assert(
          vim.wait(5000, function()
            local session = dap.session()
            return session and session.current_frame and session.current_frame.line == 4
          end),
          "run to cursor failed"
        )
      end
      dap.continue()
      assert(
        vim.wait(8000, function()
          return not dap.session()
        end, 40),
        "session did not end"
      )
      dap.clear_breakpoints()
    end)
  end
end

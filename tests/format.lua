return function(T)
  local cases = {
    { "lua", "stylua", "local t={1,2}", "local t = { 1, 2 }" },
    { "py", "ruff", "import sys\nimport os\nx=1", "import os\nimport sys\n\nx = 1" },
    { "c", "clang-format", "int main(){return 0;}", "int main() { return 0; }" },
    { "cpp", "clang-format", "int main(){return 0;}", "int main() { return 0; }" },
    { "go", "gofmt", "package main\nfunc main(){}", "package main\n\nfunc main() {}" },
    { "rs", "rustfmt", "fn main(){}", "fn main() {}" },
    { "zig", "zig", "const x=1;", "const x = 1;" },
  }
  for _, case in ipairs(cases) do
    local ext, tool, input, output = unpack(case)
    T.test("save ." .. ext .. " with " .. tool, function()
      T.need(tool)
      -- Load LLVM and the Rust toolchain before timing the actual save on a
      -- cold runner. Still require a single write with the normal timeout.
      if ext == "c" or ext == "rs" then
        local probe = vim.system({ tool }, { stdin = input .. "\n", text = true }):wait(10000)
        assert(probe.code == 0, tool .. " startup failed: " .. (probe.stderr or probe.code))
      end
      local name = "example." .. ext
      T.open(name, vim.split(input, "\n"))
      vim.cmd("silent write")
      T.eq(output, table.concat(vim.fn.readfile(name), "\n"))
    end)
  end
  T.test("manual async formatting changes only the buffer", function()
    T.need("stylua")
    T.open("manual.lua", { "local a=1" })
    local key
    for _, m in ipairs(vim.api.nvim_get_keymap("n")) do
      if m.desc == "Format buffer" then
        key = m.lhs
      end
    end
    vim.api.nvim_feedkeys(assert(key, "missing format mapping"), "mx", false)
    assert(
      vim.wait(3000, function()
        return vim.api.nvim_get_current_line() == "local a = 1"
      end),
      "format did not finish"
    )
    T.eq({ "local a=1" }, vim.fn.readfile("manual.lua"))
  end)

  -- Model a cold start without depending on machine speed or SQL dialect.
  T.test("save handles a 650 ms SQL formatter", function()
    require("lint").linters_by_ft.sql = nil
    local conform = require("conform")
    conform.formatters.slow_test = { command = "sh", args = { "-c", "sleep 0.65; sed 's/  / /g'" } }
    conform.formatters_by_ft.sql = { "slow_test" }
    vim.cmd("enew!")
    vim.cmd("file slow.sql")
    vim.bo.filetype = "sql"
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { "select  1;" })
    vim.cmd("silent write")
    T.eq({ "select 1;" }, vim.fn.readfile("slow.sql"))
  end)
end

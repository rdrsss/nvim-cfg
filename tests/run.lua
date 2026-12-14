local passed, failed = 0, 0
local function report(message)
  io.stdout:write(message .. "\n")
  io.stdout:flush()
end

local T = {
  root = vim.env.TEST_ROOT,
  cwd = vim.fn.getcwd(),
  servers = {
    "clangd",
    "lua_ls",
    "gopls",
    "rust_analyzer",
    "sqls",
    "graphql",
    "pyright",
    "zls",
    "ts_ls",
    "buf_ls",
    "taplo",
    "neocmake",
    "jsonls",
    "yamlls",
    "bashls",
    "marksman",
  },
}

function T.test(name, run)
  local ok, err = pcall(run)
  if ok then
    passed = passed + 1
    report("PASS " .. name)
  else
    failed = failed + 1
    report("FAIL " .. name .. " — " .. tostring(err))
  end
end

function T.eq(expected, actual)
  assert(vim.deep_equal(expected, actual), "expected " .. vim.inspect(expected) .. ", got " .. vim.inspect(actual))
end

function T.file(name, lines)
  vim.fn.mkdir(vim.fs.dirname(name), "p")
  assert(vim.fn.writefile(lines, name) == 0)
end

function T.open(name, lines)
  T.file(name, lines)
  vim.cmd.edit({ args = { name }, bang = true })
end

function T.need(tool)
  assert(vim.fn.executable(tool) == 1, "missing executable: " .. tool)
end

local ok, err = xpcall(function()
  assert(vim.g.test_started and vim.v.errmsg == "", "startup failed: " .. vim.v.errmsg)
  local suite = vim.env.TEST_SUITE
  if suite ~= "servers" then
    -- Keep external clients out of editor and formatter tests.
    T.enabled = {}
    for _, name in ipairs(T.servers) do
      T.enabled[name] = vim.lsp.is_enabled(name)
    end
    vim.lsp.enable(T.servers, false)
  end
  dofile(T.root .. "/tests/" .. suite .. ".lua")(T)
  assert(passed + failed > 0, "empty suite")
end, debug.traceback)
if not ok then
  report("ERROR " .. err)
end
report(("%d passed, %d failed"):format(passed, failed))
if not ok or failed > 0 then
  vim.cmd("cquit 1")
end
vim.cmd("qa!")

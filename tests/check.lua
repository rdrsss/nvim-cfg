for _, pattern in ipairs({ "init.lua", "lua/**/*.lua", "colors/*.lua", "tests/*.lua", "scripts/*.lua" }) do
  for _, file in ipairs(vim.fn.glob(pattern, false, true)) do
    assert(loadfile(file))
  end
end
local lock = vim.json.decode(table.concat(vim.fn.readfile("lazy-lock.json"), "\n"))
assert(lock["lazy.nvim"], "missing lazy.nvim pin")
for name, pin in pairs(lock) do
  assert(type(pin.branch) == "string" and pin.branch ~= "", name)
  assert(#pin.commit == 40 and pin.commit:match("^%x+$"), name)
end
print("Lua syntax and lockfile valid")

local tools = dofile("lua/config/tools.lua")
if vim.fn.has("linux") == 1 then
  assert(tools.clangd == "clangd" and tools.lldb.command == "lldb-dap", "Linux requires PATH-based LLVM tools")
else
  assert(
    tools.clangd == "/opt/homebrew/opt/llvm/bin/clangd" and tools.lldb.command == "xcrun",
    "expected Homebrew LLVM and Xcode"
  )
end

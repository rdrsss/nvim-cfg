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

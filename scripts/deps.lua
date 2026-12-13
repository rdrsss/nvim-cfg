local tools = dofile("lua/config/tools.lua")
assert(arg[1] == nil or arg[1] == "--dry-run", "Expected --dry-run or no arguments")
local missing = {}
for _, cmd in ipairs(tools.commands) do
  if vim.fn.executable(cmd) == 0 then
    missing[tools.formula[cmd] or cmd] = true
  end
end
if vim.fn.executable("/opt/homebrew/opt/llvm/bin/clangd") == 0 then
  missing.llvm = true
end
local formulas = vim.tbl_keys(missing)
table.sort(formulas)
if #formulas > 0 then
  local command = vim.list_extend({ "brew", "install" }, formulas)
  print(table.concat(command, " "))
  if arg[1] ~= "--dry-run" then
    local result = vim
      .system(command, {
        stdout = function(_, data)
          if data then
            io.stdout:write(data)
          end
        end,
        stderr = function(_, data)
          if data then
            io.stderr:write(data)
          end
        end,
      })
      :wait()
    assert(result.code == 0, "Homebrew installation failed")
  end
else
  print("System tools available")
end

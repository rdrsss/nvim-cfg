assert(vim.g.test_started and vim.v.errmsg == "", "startup failed: " .. vim.v.errmsg)
if vim.env.PROFILE_RUN == "5" then
  local loaded = {}
  for name, plugin in pairs(require("lazy.core.config").plugins) do
    if plugin._.loaded and plugin._.loaded.time then
      table.insert(loaded, { name = name, ms = plugin._.loaded.time / 1e6 })
    end
  end
  table.sort(loaded, function(a, b)
    return a.ms > b.ms
  end)
  io.stdout:write("Five slowest plugin loads on the last run (inclusive)\n")
  for i = 1, math.min(#loaded, 5) do
    io.stdout:write(("%7.2f ms  %s\n"):format(loaded[i].ms, loaded[i].name))
  end
end
vim.cmd("qa!")

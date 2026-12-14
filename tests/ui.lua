-- Executed in the child editor started by the experience group.
local state = { ft = vim.bo.filetype, text = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n") }
local ok, err = pcall(function()
  if vim.fn.argc() == 0 then
    if state.ft == "snacks_dashboard" then
      vim.api.nvim_feedkeys(vim.env.DASHBOARD_ACTION, "mx", false)
      state.after = vim.bo.filetype
      state.file = vim.fn.expand("%:t")
      state.new_file = vim.bo.buftype == "" and vim.bo.filetype == "" and vim.bo.modifiable
    end
  else
    vim.notify("notification fixture", vim.log.levels.WARN)
    for _, key in ipairs({ "nd", "nh" }) do
      assert(vim.fn.maparg(" " .. key, "n", false, true).desc, "missing " .. key)
      vim.api.nvim_feedkeys(" " .. key, "mx", false)
    end
    state.history = vim.bo.filetype == "snacks_notif_history"
      and table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false)):find("notification fixture", 1, true) ~= nil
  end
end)
if not ok then
  state.error = tostring(err)
end
vim.fn.writefile({ vim.json.encode(state) }, "report.json")
vim.cmd("qa!")

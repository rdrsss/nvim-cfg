local M = {}

-- Use curl's stdin config so expanded URLs, headers and bodies stay out of argv.
local function option(name, value)
  local escaped = value:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n"):gsub("\r", "\\r")
  return name .. ' = "' .. escaped .. '"'
end

function M.request(lines, row, env)
  local first, last = row, row
  while first > 1 and not lines[first]:match("^###") do
    first = first - 1
  end
  while last < #lines and not lines[last + 1]:match("^###") do
    last = last + 1
  end
  while first <= last and (lines[first]:match("^%s*#") or lines[first]:match("^%s*$")) do
    first = first + 1
  end
  if first > last then
    return nil, "Empty request"
  end
  local missing
  local function expand(value)
    return (
      value:gsub("{{%s*([%a_][%w_]*)%s*}}", function(key)
        if env[key] == nil then
          missing = key
        end
        return env[key]
      end)
    )
  end
  local method, url = lines[first]:match("^(%u+)%s+(%S+)%s*$")
  if not method then
    return nil, "Expected METHOD URL"
  end
  url = expand(url)
  if missing then
    return nil, "Missing variable " .. missing
  end
  if not url:match("^https?://[^%s]+$") then
    return nil, "Expected an HTTP or HTTPS URL"
  end
  local config = { option("request", method), option("url", url) }
  if method == "HEAD" then
    table.insert(config, "head")
  end
  local i = first + 1
  while i <= last and lines[i] ~= "" do
    if not lines[i]:match("^[%w_-]+:") then
      return nil, "Invalid header on line " .. i
    end
    table.insert(config, option("header", expand(lines[i])))
    i = i + 1
  end
  if i < last then
    table.insert(config, option("data-raw", expand(table.concat(lines, "\n", i + 1, last))))
  end
  if missing then
    return nil, "Missing variable " .. missing
  end
  return table.concat(config, "\n") .. "\n"
end

function M.send()
  local config, err =
    M.request(vim.api.nvim_buf_get_lines(0, 0, -1, false), vim.fn.line("."), require("config.project").env() or {})
  if not config then
    return vim.notify(err, vim.log.levels.WARN)
  end
  if vim.fn.executable("curl") == 0 then
    return vim.notify("Missing curl", vim.log.levels.ERROR)
  end
  vim.cmd("botright 14new")
  local buf = vim.api.nvim_get_current_buf()
  vim.bo.buftype = "nofile"
  vim.bo.bufhidden = "wipe"
  vim.bo.buflisted = false
  vim.bo.swapfile = false
  vim.bo.undofile = false
  vim.bo.modeline = false
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "Sending request…" })
  vim.bo.modifiable = false
  local job = vim.system(
    {
      "curl",
      "--disable",
      "--silent",
      "--show-error",
      "--include",
      "--globoff",
      "--proto",
      "=http,https",
      "--max-time",
      "30",
      "--max-filesize",
      "5242880",
      "--config",
      "-",
    },
    { stdin = config, text = true },
    vim.schedule_wrap(function(result)
      if not vim.api.nvim_buf_is_valid(buf) then
        return
      end
      local text = result.code == 0 and result.stdout
        or "curl failed with exit code " .. result.code .. "\n" .. result.stderr
      vim.bo[buf].modifiable = true
      vim.api.nvim_buf_set_lines(buf, 0, -1, false, vim.split(text, "\n"))
      vim.bo[buf].modifiable = false
      vim.bo[buf].filetype = "httpresponse"
    end)
  )
  vim.api.nvim_create_autocmd("BufWipeout", {
    buffer = buf,
    once = true,
    callback = function()
      if not job:is_closing() then
        job:kill("sigterm")
      end
    end,
  })
  vim.keymap.set("n", "<leader>ac", "<cmd>close<cr>", { buffer = buf, desc = "Close HTTP response or cancel request" })
end

return M

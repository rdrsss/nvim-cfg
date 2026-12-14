local M = { commands = {} }

local projects = {
  { "Makefile", build = { "make", "build" }, run = { "make", "run" }, test = { "make", "test" } },
  { "Cargo.toml", build = { "cargo", "build" }, run = { "cargo", "run" }, test = { "cargo", "test" } },
  { "go.mod", build = { "go", "build", "./..." }, run = { "go", "run", "." }, test = { "go", "test", "./..." } },
  { "build.zig", build = { "zig", "build" }, run = { "zig", "build", "run" }, test = { "zig", "build", "test" } },
  { "package.json", build = { "npm", "run", "build" }, run = { "npm", "start" }, test = { "npm", "test" } },
  {
    "CMakeLists.txt",
    build = { "cmake", "--build", "build" },
    test = { "ctest", "--test-dir", "build", "--output-on-failure" },
  },
  { "pyproject.toml", test = { "pytest" } },
}

local markers = { ".git", ".nvim.lua" }
for _, project in ipairs(projects) do
  table.insert(markers, project[1])
end

function M.root()
  if vim.b.project_terminal_root then
    return vim.b.project_terminal_root
  end
  local file = vim.api.nvim_buf_get_name(0)
  local start = vim.bo.buftype == "" and file ~= "" and file or vim.fn.getcwd()
  -- Only markerless files beneath the working directory share its fallback root.
  start = vim.fn.resolve(start)
  local root = vim.fs.root(start, { markers })
  if root then
    return root
  end
  local cwd = vim.fn.resolve(vim.fn.getcwd())
  return vim.fs.relpath(cwd, start) and cwd or vim.fs.dirname(start)
end

-- Keep project discovery on demand. Never scan the filesystem at startup.
function M.recent()
  local roots, seen = {}, {}
  local function add(path)
    local root = vim.fs.root(path, { markers })
    if root and not seen[root] then
      seen[root] = true
      table.insert(roots, root)
    end
  end
  add(M.root())
  for _, buf in ipairs(vim.fn.getbufinfo({ buflisted = 1 })) do
    if vim.bo[buf.bufnr].buftype == "" and vim.fn.filereadable(buf.name) == 1 then
      add(buf.name)
    end
  end
  for _, path in ipairs(vim.v.oldfiles) do
    if vim.fn.filereadable(path) == 1 then
      add(path)
    end
  end
  return roots
end

local environments = {}

function M.env(dir)
  local root = M.root()
  if dir and vim.fn.resolve(dir) ~= root then
    return nil
  end
  return environments[root]
end

function M.toggle_env()
  local dir = M.root()
  if environments[dir] then
    environments[dir] = nil
    return vim.notify("Unloaded .env for " .. dir)
  end
  local path = dir .. "/.env"
  local ok, lines = pcall(vim.fn.readfile, path)
  if not ok then
    return vim.notify("Cannot read " .. path, vim.log.levels.WARN)
  end
  -- Parse data only. Never source a project file or mutate Neovim's environment.
  local values = {}
  for i, line in ipairs(lines) do
    line = vim.trim(line)
    if line ~= "" and not line:match("^#") then
      local key, value = line:gsub("^export%s+", ""):match("^([%a_][%w_]*)%s*=%s*(.*)$")
      if not key then
        return vim.notify("Invalid assignment at .env line " .. i, vim.log.levels.WARN)
      end
      local quote = value:match([[^(['"])]])
      if quote then
        if #value < 2 or value:sub(-1) ~= quote then
          return vim.notify("Unclosed quote at .env line " .. i, vim.log.levels.WARN)
        end
        value = value:sub(2, -2)
      end
      values[key] = value
    end
  end
  environments[dir] = values
  vim.notify("Loaded " .. vim.tbl_count(values) .. " variables for " .. dir)
end

local terminals = {}

function M.terminal()
  local dir = M.root()
  local buf = terminals[dir]
  if buf and vim.api.nvim_buf_is_valid(buf) then
    local win = vim.fn.bufwinid(buf)
    if win ~= -1 then
      if vim.fn.winnr("$") == 1 then
        vim.cmd.enew()
      else
        vim.api.nvim_win_hide(win)
      end
      return
    end
    vim.cmd("botright sbuffer " .. buf)
    vim.cmd("resize 14")
  else
    vim.cmd("botright 14new")
    buf = vim.api.nvim_get_current_buf()
    vim.bo.bufhidden = "hide"
    vim.bo.buflisted = false
    vim.b.project_terminal_root = dir
    terminals[dir] = buf
    local ok, id = pcall(vim.fn.jobstart, { vim.o.shell }, {
      term = true,
      cwd = dir,
      env = M.env(dir),
      on_exit = vim.schedule_wrap(function()
        if terminals[dir] == buf then
          terminals[dir] = nil
        end
        if vim.api.nvim_buf_is_valid(buf) then
          vim.api.nvim_buf_delete(buf, { force = true })
        end
      end),
    })
    if not ok or id <= 0 then
      terminals[dir] = nil
      vim.api.nvim_buf_delete(buf, { force = true })
      return vim.notify("Could not start " .. vim.o.shell .. " in " .. dir, vim.log.levels.ERROR)
    end
  end
  vim.cmd.startinsert()
end

local job

function M.execute(argv, cwd, opts)
  opts = opts or {}
  if job then
    return vim.notify("A project command is already running", vim.log.levels.WARN)
  end
  -- A shell can catch SIGTERM and exit zero. Track the stop request separately.
  local run = { cancelled = false }
  local title = table.concat(argv, " ")
  local efm = "%DProject root: %f,%XEnd project,%\\s%#%f:%l:%c: %m,%\\s%#%f:%l: %m," .. vim.o.errorformat
  local ok, process = pcall(
    vim.system,
    argv,
    { cwd = cwd, env = opts.env, text = true, detach = vim.fn.has("unix") == 1 },
    vim.schedule_wrap(function(result)
      job = nil
      local lines = { "Project root: " .. cwd }
      for _, output in ipairs({ result.stdout, result.stderr }) do
        vim.list_extend(lines, vim.split(output, "\n", { trimempty = true }))
      end
      table.insert(lines, "End project")
      local items = vim.fn.getqflist({ lines = lines, efm = efm }).items
      -- Directory markers resolve relative filenames without changing the editor cwd.
      vim.fn.setqflist({}, " ", { title = title, items = vim.list_slice(items, 2, #items - 1) })
      if run.cancelled or result.signal == 15 then
        vim.notify(title .. " stopped")
      elseif result.code ~= 0 or result.signal ~= 0 then
        vim.notify(title .. " failed", vim.log.levels.WARN)
        vim.cmd("botright copen")
      else
        vim.notify(title .. " succeeded")
        if opts.on_success then
          opts.on_success()
        end
      end
    end)
  )
  if not ok then
    return vim.notify("Could not start " .. argv[1] .. " in " .. cwd, vim.log.levels.ERROR)
  end
  run.process = process
  job = run
end

function M.stop()
  if job then
    job.cancelled = true
    -- A negative PID signals the whole Unix process group created by detach.
    if vim.fn.has("unix") == 1 then
      vim.uv.kill(-job.process.pid, "sigterm")
    else
      job.process:kill("sigterm")
    end
  end
end

function M.run(action)
  local dir = M.root()
  local argv = (M.commands[dir] or {})[action]
  for _, project in ipairs(projects) do
    if not argv and project[action] and vim.uv.fs_stat(dir .. "/" .. project[1]) then
      argv = project[action]
    end
  end
  if not argv then
    return vim.notify("No " .. action .. " command configured for " .. dir, vim.log.levels.WARN)
  end
  if vim.fn.executable(argv[1]) == 0 then
    return vim.notify("Missing executable: " .. argv[1], vim.log.levels.ERROR)
  end
  M.execute(argv, dir, { env = M.env(dir) })
end

local function session_path()
  local dir = vim.fn.stdpath("state") .. "/sessions"
  vim.fn.mkdir(dir, "p", 448)
  return dir .. "/" .. vim.fn.sha256(M.root()) .. ".vim"
end

function M.save()
  local path = session_path()
  local options = vim.o.sessionoptions
  vim.o.sessionoptions = "buffers,folds,tabpages,winsize"
  local ok, err = pcall(vim.cmd.mksession, { args = { path }, bang = true })
  vim.o.sessionoptions = options
  if not ok then
    return vim.notify(tostring(err), vim.log.levels.ERROR)
  end
  vim.notify("Session saved for " .. M.root())
end

function M.restore()
  local path = session_path()
  if vim.fn.filereadable(path) == 0 then
    return vim.notify("No session saved for " .. M.root(), vim.log.levels.WARN)
  end
  for _, buf in ipairs(vim.fn.getbufinfo({ bufmodified = 1 })) do
    local opts = vim.bo[buf.bufnr]
    -- Drawing the read-only dashboard sets its modified flag.
    if opts.buftype ~= "terminal" and not (opts.buftype == "nofile" and opts.filetype == "snacks_dashboard") then
      return vim.notify("Save modified buffers before restoring a session", vim.log.levels.WARN)
    end
  end
  vim.cmd.source(path)
end

return M

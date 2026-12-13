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
  local file = vim.api.nvim_buf_get_name(0)
  local start = vim.bo.buftype == "" and file ~= "" and file or vim.fn.getcwd()
  return vim.fs.root(start, { markers }) or vim.fn.getcwd()
end

local job

function M.execute(argv, cwd)
  if job then
    return vim.notify("A project command is already running", vim.log.levels.WARN)
  end
  local title = table.concat(argv, " ")
  local efm = "%DProject root: %f,%XEnd project,%\\s%#%f:%l:%c: %m,%\\s%#%f:%l: %m," .. vim.o.errorformat
  job = vim.system(
    argv,
    { cwd = cwd, text = true },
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
      if result.signal == 15 then
        vim.notify(title .. " stopped")
      elseif result.code ~= 0 or result.signal ~= 0 then
        vim.notify(title .. " failed", vim.log.levels.WARN)
        vim.cmd("botright copen")
      else
        vim.notify(title .. " succeeded")
      end
    end)
  )
end

function M.stop()
  if job then
    job:kill("sigterm")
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
  M.execute(argv, dir)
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
  if #vim.fn.getbufinfo({ bufmodified = 1 }) > 0 then
    return vim.notify("Save modified buffers before restoring a session", vim.log.levels.WARN)
  end
  vim.cmd.source(path)
end

return M

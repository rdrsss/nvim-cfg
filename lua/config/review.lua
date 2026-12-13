local M = {}
local active

function M.includes(buf)
  local status = vim.b[buf].gitsigns_status_dict
  return active and status and status.root == active.root
end

local function compare(buf, base, done)
  vim.api.nvim_buf_call(buf, function()
    require("gitsigns").change_base(base, false, function(err)
      if err then
        vim.notify(tostring(err), vim.log.levels.ERROR)
      end
      if done then
        done()
      end
    end)
  end)
end

-- Changing highlights invalidates all Gitsigns buffers. Wait until every
-- revision has changed so a refresh cannot cache text from the old base.
local function compare_all(bases, done)
  local pending = vim.tbl_count(bases)
  if pending == 0 then
    return done()
  end
  for buf, base in pairs(bases) do
    compare(buf, base or nil, function()
      pending = pending - 1
      if pending == 0 then
        vim.schedule(done)
      end
    end)
  end
end

function M.attach(buf, bases)
  if not vim.api.nvim_buf_is_loaded(buf) or not M.includes(buf) or vim.bo[buf].buftype ~= "" then
    return
  end
  -- Gitsigns exposes a global base setter, but a SHA is only valid in its own repo.
  local entry = require("gitsigns.cache").cache[buf]
  if entry then
    active.previous[buf] = entry.file_mode and "FILE" or entry.git_obj.revision or false
    if bases then
      bases[buf] = active.base
    else
      compare(buf, active.base)
    end
  end
end

local function stop()
  local review = active
  active = nil
  local bases = {}
  for buf, base in pairs(review.previous) do
    local status = vim.api.nvim_buf_is_loaded(buf) and vim.b[buf].gitsigns_status_dict
    if status and status.root == review.root then
      bases[buf] = base
    end
  end
  local gs = require("gitsigns")
  compare_all(bases, function()
    if not active then
      gs.toggle_linehl(review.linehl)
      gs.toggle_word_diff(review.word_diff)
    end
  end)
  local tree = review.tree
  tree.git_base_by_worktree[review.root] = review.tree_base
  tree.dirty = true
  if vim.api.nvim_tabpage_is_valid(review.tab) then
    require("neo-tree.ui.renderer").close(tree)
    if review.restore and vim.api.nvim_get_current_tabpage() == review.tab then
      require("neo-tree.command").execute(review.restore)
    end
  end
  vim.notify("Branch review off")
end

function M.toggle(target)
  if active then
    return stop()
  end
  local status = vim.b.gitsigns_status_dict
  local root = status and status.root or vim.fs.root(0, ".git") or vim.fs.root(vim.fn.getcwd(), ".git")
  if not root then
    return vim.notify("Open a Git repository to review a branch", vim.log.levels.WARN)
  end
  if not target then
    local remote = vim
      .system({ "git", "symbolic-ref", "-q", "--short", "refs/remotes/origin/HEAD" }, { cwd = root, text = true })
      :wait(3000)
    if remote.code == 0 then
      target = vim.trim(remote.stdout)
    else
      local main = vim
        .system({ "git", "show-ref", "--verify", "--quiet", "refs/heads/main" }, { cwd = root })
        :wait(3000)
      target = main.code == 0 and "main" or "master"
    end
  end
  if target:sub(1, 1) == "-" then
    return vim.notify("Invalid review target", vim.log.levels.WARN)
  end
  local result = vim.system({ "git", "merge-base", "HEAD", target }, { cwd = root, text = true }):wait(3000)
  if result.code ~= 0 or not vim.trim(result.stdout):match("^%x+$") then
    return vim.notify("No merge-base with " .. target .. " in " .. root, vim.log.levels.WARN)
  end
  local base = vim.trim(result.stdout)
  local command = require("neo-tree.command")
  local tree = require("neo-tree.sources.manager").get_state("git_status")
  local previous = (tree.git_base_by_worktree or {})[root]
  local renderer = require("neo-tree.ui.renderer")
  local filesystem = require("neo-tree.sources.manager").get_state("filesystem")
  local restore
  if renderer.window_exists(tree) then
    restore = { source = "git_status", dir = tree.path, action = "show" }
  elseif renderer.window_exists(filesystem) then
    restore = { source = "filesystem", dir = filesystem.path, action = "show" }
  end
  command.execute({ source = "git_status", action = "show", dir = root, git_base = base })
  local config = require("gitsigns.config").config
  active = {
    root = root,
    base = base,
    previous = {},
    tree = tree,
    tree_base = previous,
    restore = restore,
    tab = vim.api.nvim_get_current_tabpage(),
    linehl = config.linehl,
    word_diff = config.word_diff,
  }
  local review, bases = active, {}
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    M.attach(buf, bases)
  end
  compare_all(bases, function()
    if active == review then
      require("gitsigns").toggle_linehl(true)
    end
  end)
  vim.notify("Reviewing against " .. target .. " (" .. base:sub(1, 8) .. ")")
end

return M

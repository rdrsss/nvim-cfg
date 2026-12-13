return function(T)
  T.need("git")
  local root = T.cwd .. "/review project"
  vim.fn.mkdir(root, "p")
  local function git(...)
    local result = vim
      .system({
        "git",
        "-c",
        "user.name=Fixture",
        "-c",
        "user.email=test@example.invalid",
        "-c",
        "commit.gpgsign=false",
        "-c",
        "core.hooksPath=/dev/null",
        ...,
      }, { cwd = root, text = true })
      :wait()
    assert(result.code == 0, result.stderr)
    return vim.trim(result.stdout)
  end
  git("init", "-q", "-b", "main")
  local function commit(file, content)
    T.file(root .. "/" .. file, { content })
    git("add", file)
    git("commit", "-qm", content)
  end
  commit("a.txt", "base")
  commit("b.txt", "original")
  local base = git("rev-parse", "HEAD")
  git("branch", "feature")
  commit("main.txt", "main only")
  git("switch", "-q", "feature")
  commit("a.txt", "feature")
  commit("b.txt", "changed")
  vim.cmd.edit(root .. "/a.txt")
  local buf = vim.api.nvim_get_current_buf()
  local function changed(b)
    return (vim.b[b].gitsigns_status_dict or {}).changed
  end
  assert(
    vim.wait(3000, function()
      return changed(buf) == 0
    end),
    "missing index diff"
  )
  T.test("invalid branch leaves index comparison intact", function()
    assert(vim.fn.exists(":BranchReview") == 2, "missing :BranchReview")
    vim.cmd("BranchReview missing-ref")
    T.eq(0, changed(buf))
  end)
  T.test("review uses merge-base for tree and current and future buffers", function()
    assert(vim.fn.maparg(" hv", "n", false, true).desc, "missing review toggle")
    local gs = require("gitsigns")
    local change_base = gs.change_base
    local early_refresh = false
    gs.change_base = function(...)
      early_refresh = require("gitsigns.config").config.linehl
      return change_base(...)
    end
    vim.api.nvim_feedkeys(" hv", "mx", false)
    gs.change_base = change_base
    assert(not early_refresh, "highlight refresh started before base change")
    assert(
      vim.wait(4000, function()
        return changed(buf) == 1 and require("gitsigns.config").config.linehl
      end),
      "no branch diff"
    )
    local state = require("neo-tree.sources.manager").get_state("git_status")
    T.eq(base, state.git_base_by_worktree[root])
    assert(
      vim.wait(3000, function()
        return state.tree and state.tree:get_node(root .. "/a.txt") and state.tree:get_node(root .. "/b.txt")
      end),
      "changed files missing in tree"
    )
    assert(not state.tree:get_node(root .. "/main.txt"), "main-only change leaked into tree")
    vim.api.nvim_set_current_win(vim.fn.bufwinid(buf))
    vim.api.nvim_feedkeys(" hr", "mx", false)
    T.eq("feature", vim.api.nvim_get_current_line())
    vim.api.nvim_feedkeys(" hw", "mx", false)
    assert(require("gitsigns.config").config.word_diff)
    vim.cmd.edit(root .. "/b.txt")
    local second = vim.api.nvim_get_current_buf()
    assert(
      vim.wait(4000, function()
        return changed(second) == 1
      end),
      "new file not compared"
    )
    for _, key in ipairs({ " hd", " hw" }) do
      assert(vim.fn.maparg(key, "n", false, true).desc, key)
    end
    vim.api.nvim_feedkeys(" hv", "mx", false)
    assert(
      vim.wait(4000, function()
        return changed(second) == 0
      end),
      "index not restored"
    )
    -- Gitsigns refreshes hidden buffers on BufEnter.
    vim.api.nvim_set_current_buf(buf)
    assert(
      vim.wait(4000, function()
        return changed(buf) == 0 and not require("gitsigns.config").config.linehl
      end),
      "hidden buffer index not restored"
    )
    assert(not require("gitsigns.config").config.word_diff)
    assert(not require("gitsigns.config").config.linehl)
    assert(not state.git_base_by_worktree[root], "tree still using review base")
    T.eq("", git("status", "--porcelain"))
  end)
  T.test("review honors an explicit target and restores the explorer", function()
    require("neo-tree.command").execute({ source = "filesystem", dir = root, action = "show" })
    vim.cmd("BranchReview HEAD~1")
    local manager = require("neo-tree.sources.manager")
    T.eq(git("rev-parse", "HEAD~1"), manager.get_state("git_status").git_base_by_worktree[root])
    vim.cmd("BranchReview")
    assert(vim.wait(3000, function()
      return require("neo-tree.ui.renderer").window_exists(manager.get_state("filesystem"))
    end))
    T.eq("", git("status", "--porcelain"))
  end)
  T.test("Diffview opens file and repository history and working changes", function()
    vim.api.nvim_set_current_buf(buf)
    T.file(root .. "/a.txt", { "edited" })
    vim.cmd("edit!")
    local tab = vim.api.nvim_get_current_tabpage()
    for _, key in ipairs({ "gf", "gl", "gd" }) do
      assert(vim.fn.maparg(" " .. key, "n", false, true).desc, key)
      vim.api.nvim_feedkeys(" " .. key, "mx", false)
      assert(
        vim.wait(5000, function()
          local view = require("diffview.lib").get_current_view()
          if not view then
            return false
          end
          local windows = vim.tbl_filter(function(win)
            return vim.wo[win].diff
          end, vim.api.nvim_tabpage_list_wins(0))
          if #windows ~= 2 then
            return false
          end
          if key == "gd" then
            return view.files and #view.files.working == 1
          end
          return view.panel.entries and #view.panel.entries == (key == "gf" and 2 or 4)
        end, 40),
        "view did not populate: " .. key
      )
      vim.api.nvim_feedkeys(" gc", "mx", false)
      assert(
        vim.wait(2000, function()
          return vim.api.nvim_get_current_tabpage() == tab
        end),
        "tab not restored"
      )
    end
  end)
end

return function(T)
  local function diagnostics()
    local ns = assert(require("lint").get_namespace("sqlfluff"), "SQLFluff did not start")
    return vim.diagnostic.get(0, { namespace = ns })
  end
  local function idle()
    return not vim.tbl_contains(require("lint").get_running(0), "sqlfluff")
  end
  local function spacing()
    for _, d in ipairs(diagnostics()) do
      if d.code == "LT01" and d.lnum == 0 then
        return true
      end
    end
    return false
  end
  -- Separate projects prevent a parent's config leaking into another case.
  for _, layout in ipairs({
    { "project root", ".", "." },
    { "inside db", "db", "." },
    { "outside project", "..", "." },
    { "nested config", ".", "db" },
  }) do
    local label, cwd, config = unpack(layout)
    local root = T.cwd .. "/" .. label .. "/project"
    local path = root .. "/db/query.sql"
    vim.fn.mkdir(root .. "/db", "p")
    T.file(root .. "/" .. config .. "/.sqlfluff", { "[sqlfluff]", "dialect = postgres" })
    vim.api.nvim_set_current_dir(root .. "/" .. cwd)
    T.open(path, { "select  1;" })
    T.test(label .. " / read reports LT01", function()
      T.need("sqlfluff")
      assert(
        vim.wait(5000, function()
          return idle() and spacing()
        end, 30),
        "missing SQLFluff spacing diagnostic"
      )
    end)
    if label == "project root" then
      T.test("InsertLeave refreshes SQL diagnostics without saving", function()
        T.need("sqlfluff")
        vim.api.nvim_buf_set_lines(0, 0, -1, false, { "select 1;" })
        vim.api.nvim_exec_autocmds("InsertLeave", { buffer = 0 })
        assert(
          vim.wait(5000, function()
            return idle() and #diagnostics() == 0
          end, 30),
          "stale LT01"
        )
        T.eq({ "select  1;" }, vim.fn.readfile(path))
      end)
      vim.api.nvim_buf_set_lines(0, 0, -1, false, { "select  1;" })
    end
    T.test(label .. " / save formats SQL", function()
      T.need("sqlfluff")
      vim.cmd("silent write")
      T.eq({ "select 1;" }, vim.fn.readfile(path))
    end)
    T.test(label .. " / save refreshes diagnostics", function()
      T.need("sqlfluff")
      assert(
        vim.wait(5000, function()
          return idle() and #diagnostics() == 0
        end, 30),
        "stale diagnostics"
      )
      -- Prove the save hook actually ran, even when the read returned nothing.
      vim.api.nvim_buf_set_lines(0, 0, -1, false, { "select  1;" })
      vim.api.nvim_exec_autocmds("BufWritePost", { buffer = 0 })
      assert(
        vim.wait(5000, function()
          return idle() and spacing()
        end, 30),
        "save hook did not report LT01"
      )
    end)
  end

  T.test("db overrides keyword case and inherits the project dialect from outside the project", function()
    vim.api.nvim_set_current_dir(T.cwd)
    T.file("both/.sqlfluff", {
      "[sqlfluff]",
      "dialect = postgres",
      "[sqlfluff:rules:capitalisation.keywords]",
      "capitalisation_policy = upper",
    })
    T.file("both/db/.sqlfluff", { "[sqlfluff:rules:capitalisation.keywords]", "capitalisation_policy = lower" })
    for _, case in ipairs({ { "db/nested", "select 1;" }, { "other", "SELECT 1;" } }) do
      local path = "both/" .. case[1] .. "/file.sql"
      T.open(path, { "Select  1;" })
      assert(vim.wait(5000, function()
        return spacing()
          and vim.tbl_contains(diagnostics(), function(d)
            return d.code == "CP01"
          end, { predicate = true })
      end))
      vim.cmd("silent write")
      T.eq({ case[2] }, vim.fn.readfile(path))
      assert(vim.wait(5000, function()
        return idle() and #diagnostics() == 0
      end))
    end
  end)

  T.test("unconfigured SQL gives feedback or uses a fallback dialect", function()
    T.need("sqlfluff")
    vim.api.nvim_set_current_dir(T.cwd)
    local notify = vim.notify
    local warned = false
    vim.notify = function(msg, ...)
      if tostring(msg):lower():find("dialect") then
        warned = true
      end
      return notify(msg, ...)
    end
    T.open("standalone.sql", { "select  1;" })
    local ok = vim.wait(4000, function()
      if warned then
        return true
      end
      for _, d in ipairs(diagnostics()) do
        if d.code == "LT01" or d.message:lower():find("dialect") then
          return true
        end
      end
    end, 30)
    vim.notify = notify
    assert(ok, "no dialect warning and no LT01")
  end)
end

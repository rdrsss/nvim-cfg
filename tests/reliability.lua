return function(T)
  T.test("a cold formatter gets one retry after a timeout", function()
    local ready = dofile(T.root .. "/tests/formatter_ready.lua")
    local attempts = 0
    local function request(_, method, _, timeout, buf)
      T.eq("textDocument/formatting", method)
      T.eq(17, buf)
      assert(timeout > 0 and timeout <= 30000)
      attempts = attempts + 1
      if attempts == 1 then
        return nil, "timeout"
      end
      return { result = {} }
    end
    ready({ request_sync = request }, {}, 17)
    T.eq(2, attempts)
  end)
  T.test("formatter errors fail immediately and persistent timeouts fail after two attempts", function()
    local ready = dofile(T.root .. "/tests/formatter_ready.lua")
    for _, reason in ipairs({ "timeout", "disconnected", "protocol error" }) do
      local attempts = 0
      local ok, err = pcall(ready, {
        request_sync = function()
          attempts = attempts + 1
          if reason == "protocol error" then
            return { err = reason }
          end
          return nil, reason
        end,
      }, {}, 17)
      assert(not ok and tostring(err):find(reason, 1, true))
      T.eq(reason == "timeout" and 2 or 1, attempts)
    end
  end)
  T.test("health checks report missing tools and remediation", function()
    local health = require("config.health")
    local old = vim.env.PATH
    vim.env.PATH = T.cwd
    local ok, missing = pcall(health.problems)
    vim.env.PATH = old
    assert(ok, missing)
    local errors = table.concat(missing, "\n")
    for _, name in ipairs({ "sqlfluff", "rg", "tree-sitter", "pytest", "debugpy-adapter", "make deps" }) do
      assert(errors:find(name, 1, true), name)
    end
  end)
  T.test("installed tools, parsers and plugins pass health checks", function()
    T.eq({}, require("config.health").problems())
  end)
  T.test("health reports lockfile errors and plugin drift", function()
    local options = require("lazy.core.config").options
    local original = options.lockfile
    local pins = vim.json.decode(table.concat(vim.fn.readfile(original), "\n"))
    pins["lazy.nvim"].commit = string.rep("0", 40)
    local function report(lines)
      T.file("fixture-lock.json", lines)
      options.lockfile = T.cwd .. "/fixture-lock.json"
      local ok, errors = pcall(require("config.health").problems)
      options.lockfile = original
      assert(ok, errors)
      return table.concat(errors, "\n")
    end
    assert(report({ "{" }):find("fixture-lock.json", 1, true))
    T.eq("lazy.nvim differs from lockfile — check :Lazy", report({ vim.json.encode(pins) }))
  end)
  T.test("headless provisioning covers configured Mason servers, adapters and JS tools", function()
    local packages = require("config.tools").packages()
    T.eq(#T.servers - 2 + 5, #packages)
    for _, name in ipairs({
      "lua-language-server",
      "json-lsp",
      "delve",
      "debugpy",
      "js-debug-adapter",
      "prettier",
      "eslint_d",
      "marksman",
      "bash-language-server",
    }) do
      assert(vim.list_contains(packages, name), name)
    end
    T.eq({}, require("config.tools").missing(packages))
    T.eq({ "fixture-uninstalled" }, require("config.tools").missing({ "debugpy", "fixture-uninstalled" }))
  end)
  T.test("dependency checks report missing tools and propagate failures", function()
    T.file("bin/brew", { "#!/bin/sh", 'echo "$@" > "$MARKER"', "exit 1" })
    assert(vim.uv.fs_chmod("bin/brew", 493))
    for _, cmd in ipairs(require("config.tools").commands) do
      if not vim.list_contains({ "rg", "npm", "node" }, cmd) then
        assert(vim.uv.fs_symlink("/usr/bin/true", "bin/" .. cmd))
      end
    end
    local function run(...)
      return vim
        .system(
          { vim.v.progpath, "-l", T.root .. "/scripts/deps.lua", ... },
          { cwd = T.root, env = { PATH = T.cwd .. "/bin", MARKER = T.cwd .. "/brew-called" }, text = true }
        )
        :wait(15000)
    end
    local plan = run("--dry-run")
    T.eq(0, plan.code)
    if vim.fn.has("linux") == 1 then
      T.eq("Missing Linux commands: clangd lldb-dap node npm rg", vim.trim(plan.stderr .. plan.stdout))
      assert(run().code ~= 0)
      assert(not vim.uv.fs_stat("brew-called"))
      return
    end
    T.eq("brew install node ripgrep", vim.trim(plan.stderr .. plan.stdout))
    assert(not vim.uv.fs_stat("brew-called"))
    assert(run().code ~= 0, "brew failure ignored")
    T.eq("install node ripgrep", vim.fn.readfile("brew-called")[1])
  end)

  T.test("failed lazy.nvim checkout leaves no broken installation", function()
    T.file("checkout/git", {
      "#!/bin/sh",
      'if [ "$1" = clone ]; then /bin/mkdir -p "$5"; exit 0; fi',
      'echo "$@" >&2',
      "exit 1",
    })
    assert(vim.uv.fs_chmod("checkout/git", 493))
    local result = vim
      .system(
        { vim.v.progpath, "-l", T.root .. "/lua/config/lazy.lua" },
        { env = { PATH = T.cwd .. "/checkout", XDG_DATA_HOME = T.cwd .. "/empty" }, text = true }
      )
      :wait(15000)
    local pin = vim.json.decode(table.concat(vim.fn.readfile(T.root .. "/lazy-lock.json"), "\n"))["lazy.nvim"].commit
    assert(result.code ~= 0 and result.stderr:find(pin, 1, true), result.stderr)
    assert(not vim.uv.fs_stat("empty/nvim/lazy/lazy.nvim"))
  end)
end

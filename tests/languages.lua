return function(T)
  T.file(".git/HEAD", { "ref: refs/heads/main" })
  T.file("web/.prettierrc", { '{"semi":false,"singleQuote":true}' })
  T.file("web/src/.prettierrc.json", { '{"semi":true,"singleQuote":true}' })
  for _, ext in ipairs({ "ts", "tsx", "js", "jsx" }) do
    T.test("Prettier follows nearest config for ." .. ext, function()
      T.need("prettier")
      for _, dir in ipairs({ "web", "web/src" }) do
        local name = dir .. "/file." .. ext
        T.open(name, { 'const msg="hello"' })
        vim.cmd("silent write")
        T.eq("const msg = 'hello'" .. (dir == "web" and "" or ";"), vim.fn.readfile(name)[1])
      end
    end)
  end
  T.test("no JS project config leaves fallback available and skips ESLint", function()
    T.open("plain.ts", { "debugger;" })
    T.eq({}, require("conform").list_formatters(0))
    T.eq({}, require("lint").get_running(0))
  end)
  T.test("package.json Prettier settings apply to typed source", function()
    T.file("pkg/package.json", { '{"prettier":{"semi":false}}' })
    T.open("pkg/module.ts", { "const n:number=2;" })
    vim.cmd("silent write")
    T.eq("const n: number = 2", vim.fn.readfile("pkg/module.ts")[1])
  end)

  T.file("web/eslint.config.cjs", {
    'module.exports = [{files:["**/*.{js,jsx,ts,tsx}"],rules:{"no-debugger":"error"}}];',
  })
  for _, ext in ipairs({ "ts", "tsx", "js", "jsx" }) do
    T.test("ESLint updates unsaved diagnostics for ." .. ext, function()
      T.need("eslint_d")
      local file = "web/src/example." .. ext
      T.open(file, { "debugger;" })
      local lint = require("lint")
      T.eq({ "eslint_d" }, lint.linters_by_ft[vim.bo.ft])
      local function found()
        for _, item in ipairs(vim.diagnostic.get(0, { namespace = lint.get_namespace("eslint_d") })) do
          if item.code == "no-debugger" then
            return true
          end
        end
        return false
      end
      assert(vim.wait(8000, found), "missing no-debugger")
      vim.api.nvim_set_current_line("const ok = true;")
      vim.api.nvim_exec_autocmds("InsertLeave", { buffer = 0 })
      assert(
        vim.wait(5000, function()
          return not found()
        end),
        "stale no-debugger"
      )
      T.eq("debugger;", vim.fn.readfile(file)[1])
      vim.cmd("bwipeout!")
    end)
  end

  T.test("nested ESLint config overrides the parent and removal clears stale diagnostics", function()
    T.file("web/sub/eslint.config.mjs", { 'export default [{rules:{"no-alert":"error"}}];' })
    T.open("web/sub/src/page.js", { "alert(1);" })
    local ns = require("lint").get_namespace("eslint_d")
    local function diagnostics()
      return vim.diagnostic.get(0, { namespace = ns })
    end
    assert(
      vim.wait(8000, function()
        return (diagnostics()[1] or {}).code == "no-alert"
      end),
      vim.inspect(diagnostics())
    )
    vim.fn.delete("web/sub/eslint.config.mjs")
    vim.fn.delete("web/eslint.config.cjs")
    vim.api.nvim_exec_autocmds("InsertLeave", { buffer = 0 })
    T.eq({}, diagnostics())
  end)

  -- Keep real catalog filename associations, substituting a local schema for the download.
  T.file("fixture.schema.json", { '{"type":"object","required":["fixtureRequired"]}' })
  local uri = vim.uri_from_fname(T.cwd .. "/fixture.schema.json")
  for _, case in ipairs({
    { "jsonls", "package.json", "{}", '{"fixtureRequired":true}' },
    { "yamlls", ".github/workflows/check.yml", "name: test", "fixtureRequired: true" },
  }) do
    local server, file, invalid, valid = unpack(case)
    T.test(server .. " applies a filename schema and clears errors", function()
      local setup = assert(vim.lsp.config[server].before_init, "missing schema setup")
      vim.lsp.config(server, {
        before_init = function(params, config)
          setup(params, config)
          if server == "jsonls" then
            for _, entry in ipairs(config.settings.json.schemas) do
              if entry.name == "package.json" then
                config.settings.json.schemas = { { url = uri, fileMatch = entry.fileMatch } }
                return
              end
            end
          else
            local yaml = config.settings.yaml
            T.eq(false, yaml.schemaStore.enable)
            for url, patterns in pairs(yaml.schemas) do
              if url:match("/github%-workflow%.json$") then
                yaml.schemas = { [uri] = patterns }
                return
              end
            end
          end
          error("missing catalog entry for " .. file)
        end,
      })
      vim.lsp.enable(server)
      T.open(file, { invalid })
      local function found()
        for _, d in ipairs(vim.diagnostic.get(0)) do
          if d.message:find("fixtureRequired", 1, true) then
            return true
          end
        end
        return false
      end
      assert(vim.wait(8000, found), vim.inspect(vim.diagnostic.get(0)))
      vim.api.nvim_set_current_line(valid)
      assert(vim.wait(5000, function()
        return not found()
      end))
      vim.cmd("bwipeout!")
    end)
  end
end

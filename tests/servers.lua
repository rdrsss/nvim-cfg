return function(T)
  local function version(tool, args)
    T.need(tool)
    local result = vim.system({ tool, args }, { text = true }):wait(3000)
    assert(result.code == 0, result.stderr)
    return assert(result.stdout:match("(%d+%.%d+)%."), result.stdout)
  end
  local zls = vim.lsp.config.zls.cmd[1]
  T.test("Zig and ZLS major.minor versions match", function()
    T.eq(version("zig", "version"), version(zls, "--version"))
  end)

  -- Keep discovery inside the fixture and use a real symlinked compilation database.
  T.need("git")
  assert(vim.system({ "git", "init", "-q" }):wait().code == 0)
  -- Keep sqls away from any personal database connections.
  T.file("sqls.yml", { "connections:", "  - driver: sqlite3", "    dataSourceName: ':memory:'" })
  vim.lsp.config("sqls", { cmd = { "sqls", "--config", T.cwd .. "/sqls.yml" } })
  T.file("go.mod", { "module example.local/test" })
  T.file("tsconfig.json", { "{}" })
  T.file("build/compile_commands.json", { "[]" })
  assert(vim.uv.fs_symlink("build/compile_commands.json", "compile_commands.json"))
  T.file("target.md", { "# Target" })
  local cases = {
    { "toml", "taplo", "taplo" },
    { "cmake", "neocmake", "neocmakelsp" },
    { "json", "jsonls", "vscode-json-language-server" },
    { "yaml", "yamlls", "yaml-language-server" },
    { "sh", "bashls", "bash-language-server", "#!/bin/bash\necho $foo" },
    { "md", "marksman", "marksman", "# Title\n\n[Target](target.md)" },
    { "cpp", "clangd", "/opt/homebrew/opt/llvm/bin/clangd" },
    { "go", "gopls", "gopls" },
    { "lua", "lua_ls", "lua-language-server" },
    { "py", "pyright", "pyright-langserver" },
    { "ts", "ts_ls", "typescript-language-server", "const x={a:1};", "const x = { a: 1 };" },
    { "zig", "zls", zls },
    {
      "proto",
      "buf_ls",
      "buf",
      'syntax="proto3";\nmessage Foo{string name=1;}',
      'syntax = "proto3";\n\nmessage Foo {\n  string name = 1;\n}',
    },
    { "rs", "rust_analyzer", "rust-analyzer" },
    { "graphql", "graphql", "graphql-lsp" },
    { "sql", "sqls", "sqls" },
  }
  local clang_command
  local start = vim.lsp.rpc.start
  vim.lsp.rpc.start = function(command, ...)
    if vim.fs.basename(command[1]) == "clangd" then
      clang_command = command
    end
    return start(command, ...)
  end
  local buffers = {}
  for _, case in ipairs(cases) do
    local ext, name, tool, input = unpack(case)
    if vim.fn.executable(tool) == 1 then
      T.open("test." .. ext, vim.split(input or "", "\n"))
      buffers[name] = vim.api.nvim_get_current_buf()
    end
  end
  local clients = {}
  for _, case in ipairs(cases) do
    local ext, name, tool, _, output = unpack(case)
    T.test("one initialized " .. name .. " client", function()
      T.need(tool)
      local filter = { name = name, bufnr = buffers[name] }
      assert(
        vim.wait(10000, function()
          local client = vim.lsp.get_clients(filter)[1]
          return client and client.initialized
        end, 50),
        "client did not initialize"
      )
      local active = vim.lsp.get_clients(filter)
      T.eq(1, #active)
      clients[name] = active[1]
    end)
    if output then
      T.test("LSP fallback formats ." .. ext, function()
        assert(clients[name], "missing client")
        vim.api.nvim_set_current_buf(buffers[name])
        -- Initialization can finish while the server is still indexing the project.
        local params = vim.lsp.util.make_formatting_params({})
        local reply, err = clients[name]:request_sync("textDocument/formatting", params, 8000, buffers[name])
        assert(reply and not reply.err, vim.inspect(err or reply))
        vim.cmd("silent write")
        T.eq(output, table.concat(vim.fn.readfile("test." .. ext), "\n"))
      end)
    end
  end
  for _, name in ipairs({ "jsonls", "yamlls" }) do
    T.test(name .. " reports invalid input", function()
      local buf = buffers[name]
      assert(clients[name], "missing " .. name)
      vim.api.nvim_set_current_buf(buf)
      vim.api.nvim_buf_set_lines(buf, 0, -1, false, { name == "jsonls" and '{"broken": ]' or "broken: [}" })
      assert(
        vim.wait(5000, function()
          return #vim.diagnostic.get(buf, { severity = vim.diagnostic.severity.ERROR }) > 0
        end, 50),
        "missing diagnostics"
      )
    end)
  end
  vim.lsp.rpc.start = start
  T.test("bashls leaves ShellCheck diagnostics to nvim-lint", function()
    T.eq("", clients.bashls.settings.bashIde.shellcheckPath)
    T.eq("", clients.bashls.settings.bashIde.shfmt.path)
    local function warnings()
      return vim.tbl_filter(function(d)
        return tostring(d.code):match("2086")
      end, vim.diagnostic.get(buffers.bashls))
    end
    assert(vim.wait(4000, function()
      return #warnings() > 0
    end))
    T.eq(1, #warnings())
  end)
  T.test("Marksman resolves Markdown links without enabling preview", function()
    local buf = buffers.marksman
    vim.api.nvim_set_current_buf(buf)
    local reply = clients.marksman:request_sync("textDocument/definition", {
      textDocument = { uri = vim.uri_from_bufnr(buf) },
      position = { line = 2, character = 11 },
    }, 5000, buf)
    assert(reply and vim.inspect(reply.result):find("/target.md", 1, true), vim.inspect(reply))
    vim.api.nvim_buf_set_lines(buf, 2, 3, false, { "[Missing](absent.md)" })
    assert(
      vim.wait(5000, function()
        return #vim.diagnostic.get(buf, { lnum = 2 }) > 0
      end),
      "missing link diagnostic"
    )
    vim.api.nvim_buf_set_lines(buf, 2, 3, false, { "[Target](target.md)" })
    assert(
      vim.wait(5000, function()
        return #vim.diagnostic.get(buf, { lnum = 2 }) == 0
      end),
      "stale link diagnostic"
    )
    T.eq(0, vim.wo.conceallevel)
    assert(not package.loaded.mdkite)
  end)
  T.test("clangd uses Homebrew LLVM and resolved compilation database", function()
    assert(clients.clangd and clang_command, "missing clangd launch")
    T.eq("/opt/homebrew/opt/llvm/bin/clangd", clang_command[1])
    local expected = "--compile-commands-dir=" .. vim.uv.fs_realpath("build")
    assert(vim.tbl_contains(clang_command, expected), vim.inspect(clang_command))
  end)
  T.test("LSP mappings are buffer-local and described", function()
    vim.api.nvim_set_current_buf(buffers.lua_ls)
    for _, key in ipairs({ "gd", "gy", "gi", "K", " ca", " rn", " d", " th" }) do
      local map = vim.fn.maparg(key, "n", false, true)
      assert(map.desc and map.buffer == 1, key)
    end
  end)
  T.test("references mapping does not overlap built-in gr mappings", function()
    vim.api.nvim_set_current_buf(buffers.lua_ls)
    local gr = vim.fn.maparg("gr", "n", false, true)
    assert(not (gr.callback or gr.rhs) or vim.fn.maparg("grr", "n", false, true).lhs == nil, "gr shadows the gr prefix")
  end)
  T.test("hint toggle is local to supported buffers", function()
    local buf = buffers.lua_ls
    vim.api.nvim_set_current_buf(buf)
    local function enabled(b)
      return vim.lsp.inlay_hint.is_enabled({ bufnr = b })
    end
    T.eq(false, enabled(buf))
    vim.api.nvim_feedkeys(" th", "mx", false)
    T.eq(true, enabled(buf))
    T.eq(false, enabled(buffers.gopls))
    vim.api.nvim_feedkeys(" th", "mx", false)
    T.eq(false, enabled(buf))
  end)
  T.test("unsupported inlay hints do not offer a toggle", function()
    local buf = buffers.pyright
    vim.api.nvim_set_current_buf(buf)
    if not clients.pyright:supports_method("textDocument/inlayHint", buf) then
      assert(not vim.fn.maparg(" th", "n", false, true).lhs, "Pyright offers an unsupported toggle")
    end
  end)
  T.test("only supported code intelligence actions have buffer mappings", function()
    for name, client in pairs(clients) do
      local buf = buffers[name]
      vim.api.nvim_buf_call(buf, function()
        for key, method in pairs({
          fS = "workspace/symbol",
          ci = "textDocument/prepareCallHierarchy",
          co = "textDocument/prepareCallHierarchy",
          cl = "textDocument/codeLens",
          tl = "textDocument/codeLens",
        }) do
          local binding = vim.fn.maparg(" " .. key, "n", false, true)
          if client:supports_method(method, buf) then
            assert(binding.buffer == 1 and binding.desc, name .. " missing " .. key)
          else
            assert(not binding.lhs, name .. " unexpected " .. key)
          end
        end
      end)
    end
  end)
  T.test("TypeScript winbar shows the enclosing class and method after an edit", function()
    local buf = buffers.ts_ls
    vim.api.nvim_set_current_buf(buf)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, {
      "class Cart {",
      "  total() {",
      "    return 1",
      "  }",
      "}",
    })
    vim.api.nvim_win_set_cursor(0, { 3, 5 })
    local bar
    local found = vim.wait(5000, function()
      -- BufEnter may still be fetching the previous symbol list when we edit.
      vim.api.nvim_exec_autocmds("CursorHold", { buffer = buf })
      bar = vim.api.nvim_eval_statusline(vim.wo.winbar, { use_winbar = true }).str
      return bar:find("Cart › total", 1, true)
    end, vim.o.updatetime)
    assert(found, "missing nested breadcrumbs in " .. tostring(bar))
  end)
  T.test("large source files skip language server attachment", function()
    assert(clients.pyright, "missing Pyright")
    local lines = vim.fn["repeat"]({ "# " .. string.rep("x", 1022) }, 2048)
    table.insert(lines, "# vim: set ft=python:")
    T.open("large.py", lines)
    local buf = vim.api.nvim_get_current_buf()
    T.eq("bigfile", vim.bo[buf].filetype)
    assert(not vim.wait(500, function()
      return #vim.lsp.get_clients({ bufnr = buf }) > 0
    end), "LSP attached to large file")
  end)
end

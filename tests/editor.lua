return function(T)
  local test, eq = T.test, T.eq
  local plugins = require("lazy.core.config").plugins
  local function map(key, mode)
    return vim.fn.maparg(key, mode or "n", false, true)
  end

  test("startup, leader, undo and default theme", function()
    eq(" ", vim.g.mapleader)
    eq(true, vim.o.undofile)
    eq("kanagawa", vim.g.colors_name)
    eq("dark", vim.o.background)
  end)

  test("loaded specs and lockfile agree", function()
    local pins = vim.json.decode(table.concat(vim.fn.readfile(T.root .. "/lazy-lock.json"), "\n"))
    for name, plugin in pairs(plugins) do
      assert(pins[name], "unlocked plugin " .. name)
      assert(vim.uv.fs_stat(plugin.dir), "missing plugin " .. name)
      pins[name] = nil
    end
    eq({}, vim.tbl_keys(pins))
  end)

  test("installed plugin revisions match lockfile", function()
    T.need("git")
    local drift = {}
    for name, pin in pairs(vim.json.decode(table.concat(vim.fn.readfile(T.root .. "/lazy-lock.json"), "\n"))) do
      local result = vim.system({ "git", "-C", plugins[name].dir, "rev-parse", "HEAD" }, { text = true }):wait(3000)
      if result.code ~= 0 or vim.trim(result.stdout) ~= pin.commit then
        table.insert(drift, name)
      end
    end
    eq({}, drift)
  end)

  test("clone failure reports Git's error", function()
    T.file("stub/git", { "#!/bin/sh", ": > stub/invoked", "echo fixture-clone-failed >&2", "exit 1" })
    assert(vim.uv.fs_chmod("stub/git", 493))
    local result = vim
      .system({
        vim.v.progpath,
        "--headless",
        "-u",
        "NONE",
        "-i",
        "NONE",
        "-l",
        T.root .. "/lua/config/lazy.lua",
      }, { env = { PATH = T.cwd .. "/stub", XDG_DATA_HOME = T.cwd .. "/empty" }, text = true })
      :wait(15000)
    assert(vim.uv.fs_stat("stub/invoked"), "git stub not invoked: " .. vim.inspect(result))
    assert((result.stderr .. result.stdout):find("fixture-clone-failed", 1, true), "original clone error lost")
  end)

  for _, cmd in ipairs({ "Telescope", "Neotree", "Octo", "MdKite", "ConformInfo" }) do
    test(":" .. cmd .. " available before first keypress", function()
      eq(2, vim.fn.exists(":" .. cmd))
    end)
  end

  test("navigation and plugin mappings have descriptions", function()
    for _, key in ipairs({
      "<C-h>",
      "<C-j>",
      "<C-k>",
      "<C-l>",
      "H",
      "L",
      "<Esc>",
      " /",
      "<C-d>",
      "<C-u>",
      " e",
      " ff",
      " fg",
      " fb",
      " fh",
      " fw",
      " fd",
      " fr",
      " fo",
      " fs",
      " go",
      " gi",
      " gp",
      " gr",
      " gS",
    }) do
      assert(map(key).desc, "missing mapping or description: " .. key)
    end
  end)
  test("formatting cannot fire halfway through a find mapping", function()
    assert(not map(" f").callback and not map(" f").rhs, "Space f is an action and a prefix")
  end)

  test("all configured language servers enabled", function()
    for name, enabled in pairs(T.enabled) do
      assert(enabled, name)
    end
  end)
  test("Mason leaves activation to the explicit LSP list", function()
    eq(false, require("mason-lspconfig.settings").current.automatic_enable)
  end)
  test("Mason manages only the expected server installations", function()
    local expected = vim.tbl_filter(function(name)
      return name ~= "clangd" and name ~= "buf_ls"
    end, T.servers)
    eq(vim.fn.sort(expected), vim.fn.sort(vim.deepcopy(require("mason-lspconfig.settings").current.ensure_installed)))
    eq("buf", vim.lsp.config.buf_ls.cmd[1])
  end)
  test("JS and TS inlay hint settings stay in sync", function()
    local cfg = vim.lsp.config.ts_ls.settings
    eq("all", cfg.typescript.inlayHints.includeInlayParameterNameHints)
    eq(cfg.javascript.inlayHints, cfg.typescript.inlayHints)
  end)

  test("resize preserves active tab and window", function()
    local win = vim.api.nvim_get_current_win()
    vim.cmd("tabnew | tabnew | tabfirst")
    vim.api.nvim_exec_autocmds("VimResized", {})
    local after = vim.api.nvim_get_current_win()
    vim.cmd("tabfirst | tabonly!")
    eq(win, after)
  end)

  test("last cursor location restored on reopening", function()
    T.open("cursor.txt", { "a", "b", "c" })
    vim.api.nvim_win_set_cursor(0, { 2, 0 })
    vim.cmd("bdelete | edit cursor.txt")
    eq(2, vim.fn.line("."))
  end)
  test("non-SQL files do not load SQL linting", function()
    assert(not plugins["nvim-lint"]._.loaded, "nvim-lint loaded on text file")
  end)

  test("visual J and K move lines", function()
    vim.cmd("normal ggVJ")
    eq({ "b", "a", "c" }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
    vim.cmd("normal K")
    vim.cmd("normal! \27")
    eq({ "a", "b", "c" }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
  end)
  test("completion, snippet expansion and autopairs load on insert", function()
    vim.api.nvim_exec_autocmds("InsertEnter", {})
    assert(package.loaded.cmp and package.loaded.luasnip and package.loaded["nvim-autopairs"])
    eq(
      { "nvim_lsp", "luasnip", "buffer", "path" },
      vim.tbl_map(function(source)
        return source.name
      end, require("cmp").get_config().sources)
    )
  end)
  for _, key in ipairs({ "J", "K" }) do
    test("typing " .. key .. " replaces a LuaSnip placeholder", function()
      vim.cmd("enew!")
      vim.api.nvim_buf_set_lines(0, 0, -1, false, { "before", "", "after" })
      vim.api.nvim_win_set_cursor(0, { 2, 0 })
      require("luasnip").lsp_expand("${1:replace}")
      vim.api.nvim_feedkeys("", "x", false)
      eq("s", vim.fn.mode())
      vim.api.nvim_feedkeys(key, "mx", false)
      vim.cmd("normal! \27")
      eq({ "before", key, "after" }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
    end)
  end
  vim.cmd("enew!")

  for _, lang in ipairs({
    "lua",
    "vim",
    "vimdoc",
    "bash",
    "json",
    "yaml",
    "markdown",
    "markdown_inline",
    "python",
    "go",
    "gomod",
    "gosum",
    "javascript",
    "typescript",
    "html",
    "css",
    "c",
    "cpp",
    "rust",
    "sql",
    "graphql",
    "zig",
    "proto",
    "tsx",
    "toml",
    "cmake",
  }) do
    test("parser provisioned and usable: " .. lang, function()
      assert(vim.tbl_contains(vim.g.test_parsers, lang), "missing from install list")
      local parser = vim.treesitter.get_string_parser("", lang)
      assert(parser and parser:parse()[1], "missing or incompatible parser")
    end)
  end
  for _, ext in ipairs({ "ts", "tsx", "jsx", "lua", "cpp", "proto", "md", "toml", "cmake", "json", "yaml" }) do
    test("highlighting starts for ." .. ext, function()
      T.open("sample." .. ext, { "example" })
      assert(vim.treesitter.highlighter.active[vim.api.nvim_get_current_buf()], "inactive for " .. vim.bo.ft)
    end)
  end
  test("Markdown keeps its source visible and preview loads only on request", function()
    T.open("toggle.md", { "# **Heading**", "[label](destination)" })
    eq(0, vim.wo.conceallevel)
    assert(not plugins["render-markdown.nvim"])
    eq(0, vim.fn.exists(":RenderMarkdown"))
    eq({}, map(" mt"))
    assert(map(" mp").desc and map(" mr").desc)
    assert(not plugins["mdkite.nvim"]._.loaded)
    assert(not plugins["kitehost.nvim"]._.loaded, "preview server eagerly loaded")
  end)
  test("browser preview serves edits on loopback and stops on toggle", function()
    assert(plugins["mdkite.nvim"] and plugins["kitehost.nvim"])
    local launch, url = vim.fn.jobstart
    vim.fn.jobstart = function(cmd, opts)
      if type(cmd) == "table" and (cmd[1] == "open" or cmd[1] == "xdg-open") then
        url = cmd[#cmd]
        return 1
      end
      return launch(cmd, opts)
    end
    local ok, err = pcall(function()
      vim.api.nvim_feedkeys(" mp", "mx", false)
      local preview = assert(package.loaded.mdkite, "preview did not load on first keypress")
      assert(
        vim.wait(3000, function()
          return url ~= nil
        end),
        "browser was not requested"
      )
      assert(url:match("^http://127%.0%.0%.1:%d+"))
      local response
      vim.system({ "curl", "-q", "--noproxy", "*", "-fsS", "--max-time", "3", url }, {}, function(result)
        response = result
      end)
      assert(vim.wait(4000, function()
        return response ~= nil
      end))
      eq(0, response.code)
      assert(response.stdout:find('data-allow-html="false"', 1, true))
      local content = preview._workspace_dir .. "/content.md"
      vim.api.nvim_buf_set_lines(0, 0, -1, false, { "# Automatic" })
      vim.api.nvim_exec_autocmds("TextChanged", { buffer = 0 })
      assert(
        vim.wait(2000, function()
          return vim.fn.readfile(content)[1] == "# Automatic"
        end),
        "live refresh failed"
      )
      vim.api.nvim_buf_set_lines(0, 0, -1, false, { "# Updated" })
      vim.api.nvim_feedkeys(" mr", "mx", false)
      eq("# Updated", vim.fn.readfile(content)[1])
      vim.api.nvim_feedkeys(" mp", "mx", false)
      assert(not preview._server_instance)
    end)
    if package.loaded.mdkite then
      package.loaded.mdkite.stop()
    end
    vim.fn.jobstart = launch
    assert(ok, err)
    vim.cmd("edit!")
    T.open("plain.txt", { "text" })
    eq({}, map(" mp"))
    eq({}, map(" mr"))
  end)
  test("Gitsigns attaches hunk commands to tracked files", function()
    T.need("git")
    T.file("repo/tracked.txt", { "original" })
    for _, cmd in ipairs({ { "init", "-q" }, { "add", "tracked.txt" } }) do
      local result = vim.system({ "git", "-C", "repo", unpack(cmd) }):wait(3000)
      assert(result.code == 0, result.stderr)
    end
    T.open("repo/tracked.txt", { "edited" })
    assert(
      vim.wait(3000, function()
        return map("]h").buffer == 1
      end),
      "Gitsigns did not attach"
    )
    for _, key in ipairs({ "]h", "[h", " hs", " hr", " hp", " hb" }) do
      assert(map(key).desc and map(key).buffer == 1, key)
    end
  end)
  test("alternate themes stay unloaded until selected", function()
    local loaded = {}
    for _, name in ipairs({ "catppuccin", "rose-pine", "gruvbox-material" }) do
      if plugins[name]._.loaded then
        table.insert(loaded, name)
      end
    end
    eq({}, loaded)
  end)
  for _, contrast in ipairs({ "soft", "medium", "hard" }) do
    for _, bg in ipairs({ "light", "dark" }) do
      local name = "gruvbox-material-" .. contrast .. "-" .. bg
      test(name, function()
        vim.cmd.colorscheme(name)
        eq("gruvbox-material", vim.g.colors_name)
        eq(bg, vim.o.background)
        eq(contrast, vim.g.gruvbox_material_background)
      end)
    end
  end
  test("Telescope native sorter and Neo-tree load", function()
    require("lazy").load({ plugins = { "telescope.nvim", "neo-tree.nvim" } })
    assert(require("telescope").extensions.fzf)
    eq(2, vim.fn.exists(":Neotree"))
  end)
end

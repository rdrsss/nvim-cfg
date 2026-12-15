-- Capture the system ZLS paired with Zig before Mason prepends its own bin directory.
local zls = vim.fn.has("mac") == 1 and "/opt/homebrew/bin/zls" or vim.fn.exepath("zls")

return {
  {
    "williamboman/mason.nvim",
    opts = {},
  },
  {
    "williamboman/mason-lspconfig.nvim",
    dependencies = { "williamboman/mason.nvim" },
    opts = {
      automatic_enable = false,
      ensure_installed = {
        "lua_ls",
        "gopls",
        "rust_analyzer",
        "sqls",
        "graphql",
        "pyright",
        "zls",
        "ts_ls",
        "taplo",
        "neocmake",
        "jsonls",
        "yamlls",
        "bashls",
        "marksman",
      },
    },
  },
  {
    "neovim/nvim-lspconfig",
    lazy = false,
    dependencies = {
      "williamboman/mason.nvim",
      "williamboman/mason-lspconfig.nvim",
      "hrsh7th/cmp-nvim-lsp",
    },
    config = function()
      vim.lsp.config("*", {
        capabilities = require("cmp_nvim_lsp").default_capabilities(),
      })

      -- nvim-lint already runs ShellCheck on unsaved edits.
      vim.lsp.config("bashls", { settings = { bashIde = { shellcheckPath = "", shfmt = { path = "" } } } })

      -- Load the catalog only when a relevant server starts.
      vim.lsp.config("jsonls", {
        settings = { json = { validate = { enable = true } } },
        before_init = function(_, config)
          local json = config.settings.json
          json.schemas = json.schemas or require("schemastore").json.schemas()
        end,
      })
      vim.lsp.config("yamlls", {
        settings = { yaml = { validate = true, schemaStore = { enable = false, url = "" } } },
        before_init = function(_, config)
          local yaml = config.settings.yaml
          yaml.schemas = yaml.schemas or require("schemastore").yaml.schemas()
        end,
      })

      vim.lsp.config("lua_ls", {
        settings = {
          Lua = {
            diagnostics = { globals = { "vim" } },
            workspace = {
              checkThirdParty = false,
              library = { vim.env.VIMRUNTIME },
            },
            telemetry = { enable = false },
          },
        },
      })

      vim.lsp.config("clangd", {
        cmd = function(dispatchers, config)
          local cmd = {
            require("config.tools").clangd,
            "--background-index",
          }
          if vim.fn.has("mac") == 1 then
            table.insert(cmd, "--experimental-modules-support")
          end
          -- C++ modules: out-of-tree module sources (e.g. libc++'s std.cppm)
          -- are only found when the compile-commands dir is forced explicitly.
          local cdb = config.root_dir and vim.fn.resolve(config.root_dir .. "/compile_commands.json")
          if cdb and vim.uv.fs_stat(cdb) then
            table.insert(cmd, "--compile-commands-dir=" .. vim.fs.dirname(cdb))
          end
          return vim.lsp.rpc.start(cmd, dispatchers, {
            cwd = config.cmd_cwd,
            env = config.cmd_env,
            detached = config.detached,
          })
        end,
        settings = {
          clangd = {
            InlayHints = {
              Designators = true,
              Enabled = true,
              ParameterNames = true,
              DeducedTypes = true,
            },
          },
        },
      })

      vim.lsp.config("gopls", {
        settings = {
          gopls = {
            hints = {
              assignVariableTypes = true,
              compositeLiteralFields = true,
              compositeLiteralTypes = true,
              constantValues = true,
              functionTypeParameters = true,
              parameterNames = true,
              rangeVariableTypes = true,
            },
          },
        },
      })

      vim.lsp.config("pyright", {
        settings = {
          python = {
            analysis = {
              typeCheckingMode = "basic",
              autoImportCompletions = true,
              diagnosticMode = "openFilesOnly",
            },
          },
        },
      })

      if vim.fn.executable(zls) == 1 then
        vim.lsp.config("zls", { cmd = { zls } })
      end

      local inlay_hints = {
        includeInlayParameterNameHints = "all",
        includeInlayParameterNameHintsWhenArgumentMatchesName = false,
        includeInlayFunctionParameterTypeHints = true,
        includeInlayVariableTypeHints = true,
        includeInlayPropertyDeclarationTypeHints = true,
        includeInlayFunctionLikeReturnTypeHints = true,
        includeInlayEnumMemberValueHints = true,
      }
      vim.lsp.config("ts_ls", {
        settings = {
          typescript = { inlayHints = inlay_hints },
          javascript = { inlayHints = inlay_hints },
        },
      })

      -- buf_ls uses the system buf executable. Mason's package targets the archived server.
      vim.lsp.enable({
        "lua_ls",
        "gopls",
        "clangd",
        "rust_analyzer",
        "sqls",
        "graphql",
        "pyright",
        "zls",
        "ts_ls",
        "buf_ls",
        "taplo",
        "neocmake",
        "jsonls",
        "yamlls",
        "bashls",
        "marksman",
      })

      local group = vim.api.nvim_create_augroup("config_lsp", { clear = true })
      local foldexpr = "v:lua.vim.lsp.foldexpr()"
      local winbar = "%t  %<%{%v:lua.require'nvim-navic'.get_location()%}"
      local function setup_windows(buf)
        for _, win in ipairs(vim.fn.win_findbuf(buf)) do
          if vim.api.nvim_win_get_config(win).relative == "" and not vim.wo[win].diff then
            local opts = vim.wo[win][0]
            if vim.b[buf].lsp_folds and opts.foldmethod == "manual" then
              opts.foldlevel = 99
              opts.foldexpr = foldexpr
              opts.foldmethod = "expr"
            elseif not vim.b[buf].lsp_folds and opts.foldexpr == foldexpr then
              opts.foldmethod = "manual"
              opts.foldexpr = vim.go.foldexpr
              opts.foldlevel = vim.go.foldlevel
            end
            if vim.b[buf].navic_client_id and opts.winbar == "" then
              opts.winbar = winbar
            elseif not vim.b[buf].navic_client_id and opts.winbar == winbar then
              opts.winbar = ""
            end
          end
        end
      end

      vim.api.nvim_create_autocmd("BufWinEnter", {
        group = group,
        callback = function(event)
          setup_windows(event.buf)
        end,
      })
      vim.api.nvim_create_autocmd({ "LspAttach", "LspDetach" }, {
        group = group,
        callback = function(event)
          local buf, id = event.buf, event.data.client_id
          if vim.b[buf].large_file then
            return
          end
          local attaching = event.event == "LspAttach"
          -- Account for the client in the event separately from the other providers.
          local function provider(method)
            local client = vim.lsp.get_client_by_id(id)
            if attaching and client and (not method or client:supports_method(method, buf)) then
              return client
            end
            for _, other in ipairs(vim.lsp.get_clients({ bufnr = buf, method = method })) do
              if other.id ~= id then
                return other
              end
            end
          end

          local function map(keys, func, desc, method)
            if provider(method) then
              if attaching then
                vim.keymap.set("n", keys, func, { buffer = buf, desc = desc })
              end
            elseif not attaching then
              vim.api.nvim_buf_call(buf, function()
                local binding = vim.fn.maparg(keys, "n", false, true)
                if binding.buffer == 1 and binding.desc == desc then
                  vim.keymap.del("n", keys, { buffer = buf })
                end
              end)
            end
          end

          map("gd", vim.lsp.buf.definition, "Go to definition")
          map("gy", vim.lsp.buf.type_definition, "Go to type definition")
          map("gi", vim.lsp.buf.implementation, "Go to implementation")
          map("K", vim.lsp.buf.hover, "Hover")
          map("<leader>ca", vim.lsp.buf.code_action, "Code action")
          map("<leader>rn", vim.lsp.buf.rename, "Rename")
          map("<leader>d", vim.diagnostic.open_float, "Diagnostics float")
          map("<leader>fS", function()
            require("telescope.builtin").lsp_dynamic_workspace_symbols()
          end, "Workspace symbols", "workspace/symbol")
          map("<leader>ci", vim.lsp.buf.incoming_calls, "Incoming calls", "textDocument/prepareCallHierarchy")
          map("<leader>co", vim.lsp.buf.outgoing_calls, "Outgoing calls", "textDocument/prepareCallHierarchy")
          map("<leader>cl", vim.lsp.codelens.run, "Run CodeLens action", "textDocument/codeLens")
          map("<leader>tl", function()
            local filter = { bufnr = buf }
            vim.lsp.codelens.enable(not vim.lsp.codelens.is_enabled(filter), filter)
          end, "Toggle CodeLens in this buffer", "textDocument/codeLens")
          map("<leader>th", function()
            local filter = { bufnr = buf }
            vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled(filter), filter)
          end, "Toggle inlay hints", "textDocument/inlayHint")

          vim.b[buf].lsp_folds = provider("textDocument/foldingRange") ~= nil
          if not attaching and vim.b[buf].navic_client_id == id then
            vim.api.nvim_clear_autocmds({ group = "navic", buffer = buf })
            require("nvim-navic.lib").clear_buffer_data(buf)
            vim.b[buf].navic_client_id, vim.b[buf].navic_client_name = nil, nil
          end
          local symbols = provider("textDocument/documentSymbol")
          if symbols and symbols.server_capabilities.documentSymbolProvider and not vim.b[buf].navic_client_id then
            vim.api.nvim_buf_call(buf, function()
              require("nvim-navic").attach(symbols, buf)
            end)
          end
          setup_windows(buf)
        end,
      })
    end,
  },
}

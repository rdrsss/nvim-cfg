return {
  "mfussenegger/nvim-dap",
  cmd = {
    "DapContinue",
    "DapToggleBreakpoint",
    "DapTerminate",
    "DapToggleRepl",
    "DapStepOver",
    "DapStepInto",
    "DapStepOut",
  },
  keys = {
    {
      "<leader>DB",
      function()
        vim.ui.input({ prompt = "Breakpoint condition: " }, function(condition)
          if condition and vim.trim(condition) ~= "" then
            require("dap").set_breakpoint(condition)
          end
        end)
      end,
      desc = "Set conditional breakpoint",
    },
    {
      "<leader>Dl",
      function()
        require("dap").list_breakpoints(true)
      end,
      desc = "List breakpoints",
    },
    {
      "<leader>DC",
      function()
        require("dap").run_to_cursor()
      end,
      desc = "Run to cursor",
    },
    { "<leader>Dc", "<cmd>DapContinue<cr>", desc = "Start or continue debugging" },
    { "<leader>Db", "<cmd>DapToggleBreakpoint<cr>", desc = "Toggle breakpoint" },
    { "<leader>Do", "<cmd>DapStepOver<cr>", desc = "Step over" },
    { "<leader>Di", "<cmd>DapStepInto<cr>", desc = "Step into" },
    { "<leader>Du", "<cmd>DapStepOut<cr>", desc = "Step out" },
    { "<leader>Dt", "<cmd>DapTerminate<cr>", desc = "Terminate debugging" },
    { "<leader>Dr", "<cmd>DapToggleRepl<cr>", desc = "Toggle debug REPL" },
    {
      "<leader>Dh",
      function()
        require("dap.ui.widgets").hover()
      end,
      desc = "Inspect value under cursor",
    },
    {
      "<leader>Ds",
      function()
        local widgets = require("dap.ui.widgets")
        widgets.centered_float(widgets.scopes)
      end,
      desc = "Inspect variables",
    },
    {
      "<leader>Df",
      function()
        local widgets = require("dap.ui.widgets")
        widgets.centered_float(widgets.frames)
      end,
      desc = "Inspect call stack",
    },
  },
  config = function()
    local dap = require("dap")
    local function cwd()
      return vim.fs.root(
        0,
        { { ".git", "go.mod", "Cargo.toml", "build.zig", "package.json", "pyproject.toml", "CMakeLists.txt" } }
      ) or vim.fn.expand("%:p:h")
    end

    dap.adapters.lldb = { type = "executable", command = "xcrun", args = { "lldb-dap" } }
    for _, ft in ipairs({ "c", "cpp", "rust", "zig" }) do
      dap.configurations[ft] = {
        {
          name = "Launch executable",
          type = "lldb",
          request = "launch",
          cwd = cwd,
          program = function()
            local path = vim.fn.input("Executable: ", cwd() .. "/", "file")
            if path == "" then
              return dap.ABORT
            end
            if vim.fn.executable(path) == 0 or vim.fn.isdirectory(path) == 1 then
              vim.notify("Choose a compiled executable with debug symbols", vim.log.levels.WARN)
              return dap.ABORT
            end
            return path
          end,
        },
      }
    end

    dap.adapters.go = {
      type = "server",
      port = "${port}",
      executable = { command = "dlv", args = { "dap", "-l", "127.0.0.1:${port}" } },
    }
    dap.configurations.go = {
      {
        name = "Debug package",
        type = "go",
        request = "launch",
        mode = "debug",
        program = "${fileDirname}",
        cwd = cwd,
      },
      {
        name = "Debug package tests",
        type = "go",
        request = "launch",
        mode = "test",
        program = "${fileDirname}",
        cwd = cwd,
      },
    }

    -- Use loopback so nvim-dap does not interrupt debugpy with SIGINT during shutdown.
    dap.adapters.python = {
      type = "server",
      host = "127.0.0.1",
      port = "${port}",
      executable = { command = "debugpy-adapter", args = { "--host", "127.0.0.1", "--port", "${port}" } },
    }
    dap.configurations.python = {
      {
        name = "Debug Python file",
        type = "python",
        request = "launch",
        program = "${file}",
        cwd = cwd,
        pythonPath = function()
          local python = cwd() .. "/.venv/bin/python"
          return vim.fn.executable(python) == 1 and python or vim.fn.exepath("python3")
        end,
      },
    }

    dap.adapters["pwa-node"] = {
      type = "server",
      port = "${port}",
      executable = { command = "js-debug-adapter", args = { "${port}", "127.0.0.1" } },
    }
    for _, ft in ipairs({ "javascript", "typescript" }) do
      dap.configurations[ft] = {
        {
          name = "Debug file with Node",
          type = "pwa-node",
          request = "launch",
          program = "${file}",
          cwd = cwd,
        },
      }
    end
  end,
}

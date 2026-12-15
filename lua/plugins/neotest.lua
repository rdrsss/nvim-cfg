-- Homebrew's pytest can use a different interpreter from python3 on PATH.
local function python(root)
  local fn = require("nio").fn
  for _, dir in ipairs({ root .. "/.venv", vim.env.VIRTUAL_ENV }) do
    local path = dir .. "/bin/python"
    if fn.executable(path) == 1 then
      return path
    end
  end
  local pytest = fn.exepath("pytest")
  if pytest ~= "" then
    local header = fn.readfile(pytest, "", 1)[1] or ""
    local path = header:match("^#!(/%S*python[%d.]*)$")
    if path and fn.executable(path) == 1 then
      return path
    end
  end
  return fn.exepath("python3")
end

local function failures(client)
  -- A streamed Go failure can have an empty output file even when the file
  -- report contains the failure. Never borrow output from a previous run.
  client.listeners.results = function(_, results, partial)
    if partial then
      return
    end
    for id, result in pairs(results) do
      local file = id:match("^(.-%.go)::")
      local report = file and results[file]
      if report and report.output and result.status == "failed" then
        local stat = result.output and vim.uv.fs_stat(result.output)
        if not stat or stat.size == 0 then
          result.output = report.output
        end
      end
    end
  end

  return {
    rerun = function()
      local path = vim.api.nvim_buf_get_name(0)
      require("nio").run(function()
        local tree, adapter = client:get_position(path)
        local failed = {}
        if tree then
          local results = client:get_results(adapter)
          -- Rerun the parent only when none of its subtests failed.
          local function collect(node)
            local before = #failed
            for _, child in ipairs(node:children()) do
              collect(child)
            end
            local pos = node:data()
            local result = results[pos.id]
            if #failed == before and pos.type == "test" and result and result.status == "failed" then
              table.insert(failed, node)
            end
          end
          collect(tree)
        end
        if #failed == 0 then
          return vim.schedule(function()
            vim.notify("No failed tests in this file")
          end)
        end
        for _, node in ipairs(failed) do
          client:run_tree(node, { adapter = adapter })
        end
      end)
    end,
  }
end

return {
  "nvim-neotest/neotest",
  dependencies = {
    "nvim-neotest/nvim-nio",
    "nvim-lua/plenary.nvim",
    "nvim-treesitter/nvim-treesitter",
    "nvim-neotest/neotest-python",
    "fredrikaverpil/neotest-golang",
  },
  cmd = "Neotest",
  keys = {
    { "<leader>Ts", "<cmd>Neotest summary toggle<cr>", desc = "Toggle test summary" },
    { "<leader>Tn", "<cmd>Neotest run<cr>", desc = "Run nearest test" },
    {
      "<leader>Tf",
      function()
        require("neotest").run.run(vim.fn.expand("%:p"))
      end,
      desc = "Run tests in file",
    },
    { "<leader>Td", "<cmd>Neotest run strategy=dap<cr>", desc = "Debug nearest test" },
    {
      "<leader>Tl",
      function()
        require("neotest").run.run_last()
      end,
      desc = "Repeat last Neotest run",
    },
    { "<leader>Tx", "<cmd>Neotest stop<cr>", desc = "Stop nearest test" },
    { "<leader>To", "<cmd>Neotest output short=true enter=true<cr>", desc = "Open test output" },
    { "<leader>Tj", "<cmd>Neotest jump next status=failed<cr>", desc = "Next failed test" },
    { "<leader>Tk", "<cmd>Neotest jump prev status=failed<cr>", desc = "Previous failed test" },
    {
      "<leader>Tr",
      function()
        require("neotest").failures.rerun()
      end,
      desc = "Rerun failed tests in file",
    },
  },
  opts = function()
    return {
      adapters = {
        require("neotest-python")({ runner = "pytest", python = python }),
        require("neotest-golang")({
          go_test_args = { "-v", "-count=1" },
          dap_mode = "manual",
          dap_manual_config = function()
            return { name = "Debug Go test", type = "go", request = "launch", mode = "test" }
          end,
        }),
      },
      consumers = { failures = failures },
      output = { open_on_run = false },
      quickfix = { enabled = false },
    }
  end,
}

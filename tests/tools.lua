return function(T)
  local function press(key)
    assert(vim.fn.maparg(" " .. key, "n", false, true).desc, "missing mapping " .. key)
    vim.api.nvim_feedkeys(" " .. key, "mx", false)
  end

  T.test("diagnostics panel stays open and refreshes across buffers", function()
    local ns = vim.api.nvim_create_namespace("panel-test")
    T.open("first.txt", { "first" })
    local first = vim.api.nvim_get_current_buf()
    vim.diagnostic.set(ns, first, { { lnum = 0, col = 0, message = "first" } })
    T.open("second.txt", { "second" })
    local second = vim.api.nvim_get_current_buf()
    vim.diagnostic.set(ns, second, { { lnum = 0, col = 0, message = "second" } })
    press("xx")
    local trouble = require("trouble")
    local function count(n)
      assert(
        vim.wait(3000, function()
          return trouble.is_open("diagnostics") and #trouble.get_items("diagnostics") == n
        end, 30),
        "expected "
          .. n
          .. " diagnostics, got "
          .. #trouble.get_items("diagnostics")
          .. " open="
          .. tostring(trouble.is_open("diagnostics"))
      )
    end
    count(2)
    -- The panel's first result arrives before it subscribes to diagnostic changes.
    assert(
      vim.wait(2000, function()
        for _, win in ipairs(vim.api.nvim_list_wins()) do
          if vim.w[win].trouble then
            return true
          end
        end
      end, 20),
      "panel did not mount"
    )
    vim.diagnostic.set(ns, first, {})
    vim.diagnostic.set(ns, second, {})
    count(0)
    vim.diagnostic.set(ns, second, { { lnum = 0, col = 0, message = "again" } })
    count(1)
    press("xx")
    assert(vim.wait(1000, function()
      return not trouble.is_open("diagnostics")
    end))
    vim.diagnostic.set(ns, first, { { lnum = 0, col = 0, message = "first" } })
    press("xb")
    count(1)
    T.eq(second, trouble.get_items("diagnostics")[1].buf)
    press("xb")
  end)
end

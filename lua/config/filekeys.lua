-- Load plugins via commands or require. A lazy key handler can replay itself
-- if the buffer no longer has the filetype that installed the mapping.
local bindings = {}

vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("config_filekeys", { clear = true }),
  callback = function(event)
    local previous = vim.b[event.buf].mapped_filetype
    if not previous and not bindings[event.match] then
      return
    end
    vim.api.nvim_buf_call(event.buf, function()
      for _, key in ipairs(bindings[previous] or {}) do
        local map = vim.fn.maparg(key[1], key.mode, false, true)
        -- Leave any replacement installed by the user or another plugin alone.
        if map.buffer == 1 and map.callback == key.callback then
          vim.keymap.del(key.mode, key[1], { buffer = event.buf })
        end
      end
      for _, key in ipairs(bindings[event.match] or {}) do
        if vim.fn.maparg(key[1], key.mode, false, true).buffer ~= 1 then
          -- Expression mappings preserve the visual range for :DB.
          vim.keymap.set(key.mode, key[1], key.callback, {
            buffer = event.buf,
            desc = key.desc,
            expr = type(key[2]) == "string",
          })
        end
      end
    end)
    vim.b[event.buf].mapped_filetype = bindings[event.match] and event.match or nil
  end,
})

return function(ft, keys)
  bindings[ft] = keys
  for _, key in ipairs(keys) do
    key.mode = key.mode or "n"
    local action = key[2]
    key.callback = function()
      if vim.bo.filetype ~= ft then
        return ""
      end
      if type(action) == "function" then
        return action()
      end
      return action
    end
  end
end

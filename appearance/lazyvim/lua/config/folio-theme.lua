local M = {}

function M.setup()
  if M.watcher then return end
  local uv = vim.uv or vim.loop
  local watcher = uv.new_fs_event()
  M.watcher = watcher
  local directory = vim.fn.stdpath("config") .. "/colors"
  local function reload()
    if vim.g.colors_name == "folio" then
      pcall(vim.cmd.colorscheme, "folio")
    end
  end
  watcher:start(directory, {}, vim.schedule_wrap(function(_, filename)
    if filename == "folio.lua" then
      reload()
    end
  end))
  vim.api.nvim_create_autocmd("FocusGained", { callback = reload })
  vim.api.nvim_create_autocmd("VimLeavePre", {
    once = true,
    callback = function()
      watcher:stop()
      if not watcher:is_closing() then watcher:close() end
    end,
  })
end

return M

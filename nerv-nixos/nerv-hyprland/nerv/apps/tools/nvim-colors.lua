-- The color scheme "nerv". The colors are in the look of the moment; a change reaches an open Neovim within a second.
local file = (vim.env.XDG_STATE_HOME or vim.env.HOME .. "/.local/state") .. "/nerv/look/nvim.lua"
local function paint()
  vim.cmd("highlight clear")
  vim.o.background, vim.o.termguicolors = "dark", true
  local good = pcall(dofile, file)
  vim.g.colors_name = good and "nerv" or "default"
end
paint()
if not vim.g.nerv_watch and vim.uv.fs_stat(file) then
  vim.g.nerv_watch = true
  local poll = vim.uv.new_fs_poll()
  poll:start(file, 1000, vim.schedule_wrap(function()
    if vim.g.colors_name == "nerv" then paint(); vim.api.nvim_exec_autocmds("ColorScheme", { pattern = "nerv" }) end
  end))
  poll:unref()
end

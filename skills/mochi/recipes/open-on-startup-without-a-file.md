# Open on startup without a file

A start screen opens when Neovim starts with nothing to edit: no file argument,
no text read from stdin, no session restored. Check that once Neovim has
started. A plugin loaded later, such as one lazy-loaded or sourced by hand, has
missed `VimEnter`, so check at once then.

```lua
local m = require("mochi")

local function open()
  local win = Mochi.window({ width = 40, height = 3, border = "rounded", enter = true })
  local view = Mochi.view(win)
  view:render(m.block({ "Good morning", style = "MochiTitle", padding = { 0, 1 } }))
  win:on("WinClosed", function()
    view:destroy()
  end, { win = true })
end

--- Whether Neovim started on one empty buffer, with nothing to edit.
local function started_empty()
  if vim.fn.argc() > 0 then
    return false
  end
  local buf = vim.api.nvim_get_current_buf()
  return vim.api.nvim_buf_get_name(buf) == ""
    and vim.bo[buf].buftype == ""
    and not vim.bo[buf].modified
    and vim.api.nvim_buf_line_count(buf) == 1
    and vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] == ""
end

local function open_if_empty()
  if started_empty() then
    open()
  end
end

if vim.v.vim_did_enter == 1 then
  open_if_empty()
else
  vim.api.nvim_create_autocmd("VimEnter", { once = true, callback = open_if_empty })
end
```

Give the user a command too, such as `:Dashboard`, to open it again later.

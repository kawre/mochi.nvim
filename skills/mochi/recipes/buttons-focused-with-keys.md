# Buttons focused with keys

A button runs `on_press` when it is clicked or pressed with `<CR>` under the
cursor. To focus one from a key, keep the focus in a signal, style the button
from it, and bind the keys yourself: there is no call that moves focus to an
element.

```lua
local m = require("mochi")

local items = {
  { key = "f", label = "Files" },
  { key = "g", label = "Git" },
  { key = "d", label = "Docker" },
}
local focus = m.signal(1)

local function open(i)
  vim.notify("open " .. items[i].label)
end

local buttons = {}
for i, item in ipairs(items) do
  buttons[i] = m.button({
    on_press = function()
      focus(i)
      open(i)
    end,
    style = function()
      return focus() == i and "Visual" or "CursorLine"
    end,
    padding = { 0, 1 },
    m.inline(item.label .. " "),
    m.inline(item.key, "Special"),
  })
end

local win = Mochi.window({ width = 44, height = 3, border = "rounded", enter = true })
local view = Mochi.view(win, { hide_cursor = true, press_key = false })
view:render(m.flex({ gap = 2, buttons }))

for i, item in ipairs(items) do
  win:map("n", item.key, function()
    focus(i)
  end, { desc = item.label })
end
win:map("n", "l", function()
  focus(focus() % #items + 1)
end, { desc = "next button" })
win:map("n", "h", function()
  focus((focus() - 2) % #items + 1)
end, { desc = "previous button" })
win:map("n", "<CR>", function()
  open(focus())
end, { desc = "open the focused one" })
```

# Animated progress bar

`m.animated` is a number that moves to what you write to it, and reads like a
signal, so it goes straight to a `value`. Create it inside `m.component` so the
animation stops cleanly when the view is destroyed.

```lua
local m = require("mochi")

local Bar = m.component(function()
  local value = m.animated(0, { duration = 800, easing = "out_cubic" })
  value(0.7)

  return m.flex({
    gap = 1,
    m.progress({ value = value, width = 30, style = "DiffAdd", track = "CursorLine" }),
    m.inline(function()
      return ("%d%%"):format(math.floor(value() * 100 + 0.5))
    end),
  })
end)

local win = Mochi.window({ width = 40, height = 3, border = "rounded", enter = true })
local view = Mochi.view(win)
view:render(Bar())

win:map("n", "q", function()
  view:destroy()
  win:close()
end, { desc = "close" })
```

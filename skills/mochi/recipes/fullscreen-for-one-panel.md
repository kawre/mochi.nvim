# Fullscreen for one panel

Show a panel big, and the screen as it was when you leave. Keep a signal for
the mode and let `m.show` pick the layout: the state of the app lives outside
both, so nothing is lost when it switches.

```lua
local m = require("mochi")

local full = m.signal(false)

local function Files()
  return m.block({
    width = 24,
    border = "rounded",
    padding = { 0, 1 },
    m.block("Files", "Title"),
    m.block("init.lua"),
    m.block("plugins.lua"),
  })
end

local function Logs(count)
  local rows = {}
  for i = 1, count do
    rows[i] = m.block(("12:00:%02d  request ok"):format(i), "Comment")
  end
  return m.block({
    grow = 1,
    border = "rounded",
    padding = { 0, 1 },
    m.block("Logs", "Title"),
    rows,
  })
end

local win = Mochi.window({ width = 70, height = 12, border = "rounded", enter = true })
Mochi.view(win):render(m.show(full, Logs(8), m.flex({ gap = 1, Files(), Logs(3) })))

win:map("n", "f", function()
  full(not full())
end, { desc = "fullscreen or not" })
```

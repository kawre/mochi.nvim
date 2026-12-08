# Entrances one after another, and a number that counts up

Rows that appear one by one and a number that runs up to its value are a
signal written later, a little at a time. An `m.show` with a placeholder keeps
the row's height, so nothing jumps as the rows arrive. `m.animated` moves a
number towards what you write to it.

```lua
local m = require("mochi")

local ITEMS = { "Projects", "Pull requests", "Today" }

local shown = m.signal(0)
local sessions = m.animated(0, { duration = 900, easing = "out_cubic" })

local rows = {}
for i, item in ipairs(ITEMS) do
  rows[i] = m.show(function()
    return shown() >= i
  end, m.block(item), m.block(" "))
end

local win = Mochi.window({ width = 36, height = 7, border = "rounded", enter = true })
Mochi.view(win):render(m.block({
  padding = { 0, 1 },
  m.block({
    m.inline(function()
      return tostring(math.floor(sessions() + 0.5))
    end, "Number"),
    m.inline(" sessions this week"),
  }),
  rows,
}))

vim.defer_fn(function()
  sessions(1284)
end, 200)
for i = 1, #ITEMS do
  vim.defer_fn(function()
    shown(i)
  end, 250 * i)
end
```

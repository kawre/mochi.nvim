# Rows that come and go

`starting` is where a row `m.each` adds enters from, as CSS `@starting-style`,
and `leaving` is where a removed row goes before it unmounts: `m.each` keeps
it until it gets there. Rows of the first list do not play `starting`, so the
list does not move as it first appears. The same works in `m.show`.

```lua
local m = require("mochi")

local items = m.signal({ "apples", "bread", "coffee" })
local count = #items()

local win = Mochi.window({ width = 40, height = 10, border = "rounded", enter = true })
local view = Mochi.view(win, { hide_cursor = true })
view:render(m.block({
  padding = { 0, 1 },
  m.block("a add · d remove the first", "Comment"),
  m.each(items, function(item)
    return m.block({
      height = "auto",
      overflow_y = "clip",
      -- New rows grow from no height, and removed ones shrink to none before
      -- they go, so the rows below move instead of jumping.
      transition = { height = 150, padding_left = 150 },
      starting = { height = 0, padding_left = 6 },
      leaving = { height = 0, padding_left = 6 },
      m.inline("• ", "Comment"),
      m.inline(item()),
    })
  end),
}))

win:map("n", "a", function()
  count = count + 1
  local next_items = vim.list_slice(items())
  next_items[#next_items + 1] = "item " .. count
  items(next_items)
end, { desc = "add a row" })
win:map("n", "d", function()
  items(vim.list_slice(items(), 2))
end, { desc = "remove the first row" })
win:map("n", "q", function()
  view:destroy()
  win:close()
end, { desc = "close" })
```

# A panel that opens and closes

Any prop measured in cells can move instead of jumping: give the element a
`transition` and change the prop. `height = "auto"` moves too, to the height
of the content, as CSS `interpolate-size` lets it. `overflow_y = "clip"` hides
the rows that do not fit yet. `m.motion.collapse` is this, with the content
unmounted while it is closed.

```lua
local m = require("mochi")

local open = m.signal(false)

local win = Mochi.window({ width = 40, height = 8, border = "rounded", enter = true })
local view = Mochi.view(win, { hide_cursor = true })
view:render(m.block({
  padding = { 0, 1 },
  m.block({
    m.inline(function()
      return open() and "▾ " or "▸ "
    end, "Comment"),
    m.inline("Details", "Title"),
  }),
  m.block({
    -- `auto` is the height of the content; it moves there and back to 0.
    height = function()
      return open() and "auto" or 0
    end,
    overflow_y = "clip",
    transition = { height = 150 },
    m.block("Size     4.2 MB", "Comment"),
    m.block("Modified today", "Comment"),
    m.block("Owner    you", "Comment"),
  }),
  m.block("press <CR> to open", "NonText"),
}))

win:map("n", "<CR>", function()
  open(not open())
end, { desc = "open or close the panel" })
win:map("n", "q", function()
  view:destroy()
  win:close()
end, { desc = "close" })
```

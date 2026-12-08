# Footer pinned to the bottom

A status bar that stays at the bottom of the window however short the content
is. Whether a screen shows keys at all is `design.md` section 6. `position = "absolute"` with `bottom = 0` measures from the box it sits in,
and a block is only as tall as its content, so give the root block the height
of the window. `height = "full"` does not do this.

```lua
local m = require("mochi")

local HEIGHT = 12
local win = Mochi.window({ width = 50, height = HEIGHT, border = "rounded", enter = true })
local view = Mochi.view(win)

view:render(m.block({
  height = HEIGHT, -- as tall as the window; use function() return view:rows() end for a full-screen one
  m.block("Inbox", "Title"),
  m.block("3 new messages", "Comment"),
  m.block({
    position = "absolute",
    bottom = 0,
    left = 0,
    right = 0,
    style = "StatusLine",
    padding = { 0, 1 },
    "3 new    synced 2 min ago",
  }),
}))

win:map("n", "q", function()
  view:destroy()
  win:close()
end)
```

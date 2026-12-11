# Full-screen app

A float as big as the editor. `0` fills all columns and the editor height
(leaving the command line on Neovim 0.12+), so the UI covers whatever is under
it. `hide_cursor` is for views that show their own selection, and
`press_key = false` frees `<CR>` when you bind it yourself.

```lua
local m = require("mochi")

local win = Mochi.window({
  position = "float",
  width = 0,
  height = 0,
  border = "none",
  minimal = true,
  enter = true,
  backdrop = false,
})
local view = Mochi.view(win, { hide_cursor = true, press_key = false })

view:render(m.block({
  padding = { 1, 2 },
  m.block("My app", "Title"),
  m.block("press q to close", "Comment"),
}))

-- The view first, then the window (SKILL.md, Pitfalls).
win:map("n", "q", function()
  view:destroy()
  win:close()
end, { desc = "close" })
```

Count the rows: content taller than the window is cut off at the bottom, so
the last row is the one that goes missing. A border adds two
rows and two columns.

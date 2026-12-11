# Border that lights up

`border`, `border_sides` and `border_style` all take functions. Changing
`border_style` repaints the border in place without laying the box out again.

```lua
local m = require("mochi")

local lit = m.signal(false)

local win = Mochi.window({ width = 30, height = 5, enter = true })
Mochi.view(win):render(m.block({
  border = "rounded",
  border_style = function()
    return lit() and "Title" or "FloatBorder"
  end,
  padding = { 0, 1 },
  "content",
}))

win:map("n", "t", function()
  lit(not lit())
end, { desc = "light the border or not" })
```

# One line that ends in an ellipsis

Text that must not wrap, in a row with other things. The text needs `nowrap`,
`overflow_x = "hidden"` on its own box, which also lets the flex item shrink
below its text, and a share of the row with `grow` and `basis = 0`. Without
`hidden` the text keeps its full width and pushes what follows it out of the
row. If these rows live inside a flex card in a multi-column layout, give the
outer flex item `min_width = 0` (or `overflow_x = "hidden"`) too so the card
does not expand past the window.

```lua
local m = require("mochi")

local win = Mochi.window({ width = 40, height = 3, border = "rounded", enter = true })
Mochi.view(win):render(m.flex({
  gap = 1,
  m.inline("MKP-142", "Identifier"),
  m.block({
    "A very long title that does not fit in the row at all",
    grow = 1,
    basis = 0,
    white_space = "nowrap",
    overflow_x = "hidden",
    text_overflow = "…",
  }),
  m.inline("IN PROG", "DiffChange"),
}))
```

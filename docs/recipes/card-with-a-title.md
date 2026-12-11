# Card with a title

There is no `title` prop on a bordered block: put the title in the first row.
A function makes it a card you can use again.

```lua
local m = require("mochi")

local function Card(title, children)
  return m.block({
    border = "rounded",
    border_style = "FloatBorder",
    padding = { 0, 1 },
    m.flex({
      justify = "between",
      m.inline(title, "Title"),
      m.inline("2 items", "Comment"),
    }),
    m.newl(),
    children,
  })
end

local win = Mochi.window({ width = 40, height = 8, border = "rounded", enter = true })
Mochi.view(win):render(m.block({
  Card("Projects", {
    m.block("mochi.nvim"),
    m.block("dotfiles"),
  }),
}))
```

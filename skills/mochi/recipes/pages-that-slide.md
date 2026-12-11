# Pages that slide

`m.motion.slide` shows the page for a key and slides when the key changes. The
old page unmounts when it is gone, so its keys and timers stop with it. Each
page fills the width of the slide, which clips them as they move.

```lua
local m = require("mochi")

local pages = { "Overview", "Details", "Settings" }
local page = m.signal(1)

local win = Mochi.window({ width = 40, height = 6, border = "rounded", enter = true })
Mochi.view(win, { hide_cursor = true }):render(m.block({
  m.motion.slide(page, function(i)
    return m.block({
      padding = { 1, 2 },
      m.block(pages[i], "Title"),
      m.block(("page %d of %d"):format(i, #pages), "Comment"),
    })
  end, { duration = 250 }),
}))

-- `h` and `l` stay movement, so pages go on other keys.
win:map("n", "<Tab>", function()
  page(page() % #pages + 1)
end, { desc = "next page" })
win:map("n", "<S-Tab>", function()
  page((page() - 2) % #pages + 1)
end, { desc = "previous page" })
```

# List moved with keys

A component keeps the selection in a signal and binds keys with `m.use_key`,
which stops binding them when the component unmounts. Each row reads the
signal in its `style` function, so moving the selection restyles two rows and
lays nothing out.

```lua
local m = require("mochi")

local List = m.component(function(props)
  local selected = m.signal(1)

  local function move(step)
    selected((selected() - 1 + step) % #props.items + 1)
  end
  m.use_key("j", function()
    move(1)
  end, { desc = "next item" })
  m.use_key("k", function()
    move(-1)
  end, { desc = "previous item" })
  m.use_key("<CR>", function()
    props.on_select(props.items[selected()])
  end, { desc = "choose the item" })

  local rows = {}
  for i, item in ipairs(props.items) do
    rows[i] = m.block({
      " " .. item,
      style = function()
        return selected() == i and "Visual" or nil
      end,
    })
  end
  return m.block(rows)
end)

local win = Mochi.window({ width = 30, height = 6, border = "rounded", enter = true })
local view = Mochi.view(win, { hide_cursor = true })
win:on("WinClosed", function()
  view:destroy()
end, { win = true })
view:render(List({
  items = { "Files", "Git", "Docker" },
  on_select = function(item)
    vim.notify("open " .. item)
  end,
}))
```

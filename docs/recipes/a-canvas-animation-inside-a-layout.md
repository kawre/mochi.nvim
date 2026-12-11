# A canvas animation inside a layout

A canvas is a grid of cells that you draw on yourself. Its `draw` runs again
whenever a signal it reads changes, and runs no layout, so it is the way to
animate something every few milliseconds inside a normal layout. Give it
`display = "block"`, or it sits in the line like a word. Stop the timer with
the view.

```lua
local m = require("mochi")

local tick = m.signal(0)

local Wave = m.component(function()
  local timer = assert(vim.uv.new_timer())
  timer:start(
    0,
    100,
    vim.schedule_wrap(function()
      tick(tick() + 1)
    end)
  )
  m.on_cleanup(function()
    timer:stop()
    timer:close()
  end)

  return m.canvas({
    width = 24,
    height = 3,
    display = "block",
    draw = function(ctx)
      local t = tick()
      for x = 0, 23 do
        local y = 1 + math.floor(math.sin((x + t) / 3) + 0.5)
        ctx:set(x, y, "●", "Special")
      end
    end,
  })
end)

local win = Mochi.window({ width = 30, height = 7, border = "rounded", enter = true })
local view = Mochi.view(win)
view:render(m.block({
  padding = { 0, 1 },
  m.block("Syncing", "Title"),
  Wave(),
  m.block("a canvas next to text", "Comment"),
}))

win:map("n", "q", function()
  view:destroy()
  win:close()
end, { desc = "close" })
```

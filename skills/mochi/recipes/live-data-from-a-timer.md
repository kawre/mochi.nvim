# Live data from a timer

Write a signal from a timer and the text that reads it updates. Stop the timer
in `m.on_cleanup`: it runs when the view is destroyed, and a timer started in a
component outlives it otherwise. Closing the window does not stop the view, so
close with `view:destroy()` first, as the full-screen app does. Timers run
outside the main loop, so wrap the callback in `vim.schedule_wrap`.

```lua
local m = require("mochi")

local Clock = m.component(function()
  local now = m.signal(os.date("%H:%M:%S"))

  local timer = assert(vim.uv.new_timer())
  timer:start(
    1000,
    1000,
    vim.schedule_wrap(function()
      now(os.date("%H:%M:%S"))
    end)
  )
  m.on_cleanup(function()
    timer:stop()
    timer:close()
  end)

  return m.inline(now, "Number")
end)

local win = Mochi.window({ width = 30, height = 3, border = "rounded", enter = true })
local view = Mochi.view(win)
view:render(m.block({
  m.inline("It is ", "Comment"),
  Clock(),
}))

win:map("n", "q", function()
  view:destroy() -- stops the timer and unregisters the view, then the window goes
  win:close()
end, { desc = "close" })
```

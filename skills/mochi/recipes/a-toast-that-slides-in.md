# A toast that slides in

`starting` and `leaving` can be functions: `starting` gets the size of the
space the element enters and `leaving` its own, here to start and end past the
right edge. The toast is `absolute`, over the content, placed against the
nearest `relative` box, whose `overflow_x = "clip"` hides it past the edge as
in CSS.

```lua
local m = require("mochi")

local message = m.signal(nil)
local timer = assert(vim.uv.new_timer())

local function toast(text)
  message(text)
  timer:stop()
  timer:start(
    1500,
    0,
    vim.schedule_wrap(function()
      message(nil)
    end)
  )
end

local win = Mochi.window({ width = 40, height = 6, border = "rounded", enter = true })
local view = Mochi.view(win, { hide_cursor = true })
view:render(m.block({
  -- What the toast is placed against, and what hides it past the edge.
  position = "relative",
  overflow_x = "clip",
  m.block("press s to save", "Comment"),
  m.block("the toast floats over this line", "Comment"),
  m.show(function()
    return message() ~= nil
  end, function()
    return m.block({
      position = "absolute",
      top = 0,
      right = 0,
      border = "rounded",
      padding = { 0, 1 },
      transition = { right = 200 },
      -- In from past the right edge, and back out the same way.
      starting = function(space)
        return { right = -space.width }
      end,
      leaving = function(box)
        return { right = -box.width }
      end,
      m.inline(function()
        return message() or "Saved"
      end, "DiagnosticOk"),
    })
  end),
}))

win:map("n", "s", function()
  toast("Saved")
end, { desc = "save" })
win:map("n", "q", function()
  timer:stop()
  timer:close()
  view:destroy()
  win:close()
end, { desc = "close" })
```

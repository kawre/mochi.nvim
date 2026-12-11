# Toast

A box laid out apart from the flow with `position = "absolute"`, shown while a
signal holds text. Restarting a single `vim.uv` timer ensures a newer toast is
never cleared by an older one, and `m.on_cleanup` stops the timer if the view
closes while a toast is visible.

```lua
local m = require("mochi")

local App = m.component(function()
  local toast = m.signal(nil)
  local timer = assert(vim.uv.new_timer())

  local function flash(text, ms)
    toast(text)
    timer:stop()
    timer:start(
      ms or 1500,
      0,
      vim.schedule_wrap(function()
        toast(nil)
      end)
    )
  end

  m.on_cleanup(function()
    timer:stop()
    timer:close()
  end)

  m.use_key("s", function()
    flash("Saved")
  end, { desc = "save" })

  return m.block({
    m.block("press s to save", "Comment"),
    m.show(
      function()
        return toast() ~= nil
      end,
      m.block({
        position = "absolute",
        top = 0,
        right = 0,
        z = 10,
        border = "rounded",
        padding = { 0, 1 },
        m.inline(function()
          return toast() or ""
        end, "DiagnosticOk"),
      })
    ),
  })
end)

local win = Mochi.window({ width = 40, height = 6, border = "rounded", enter = true })
local view = Mochi.view(win)
view:render(App())

win:map("n", "q", function()
  view:destroy()
  win:close()
end, { desc = "close" })
```

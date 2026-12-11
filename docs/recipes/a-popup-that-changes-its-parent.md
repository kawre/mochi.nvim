# A popup that changes its parent

The popup is a window and a view of its own, and what it decides goes to the
parent through a signal the parent already reads. Close the popup's view,
then its window. The parent frees `<CR>` with `press_key = false`.

```lua
local m = require("mochi")

local status = m.signal("running")

local win = Mochi.window({ width = 40, height = 5, border = "rounded", enter = true })
local view = Mochi.view(win, { press_key = false })
view:render(m.block({
  padding = { 0, 1 },
  m.block({ m.inline("api is "), m.inline(status, "String") }),
  m.block("press <CR> for actions", "Comment"),
}))

local function open_actions()
  local pop = Mochi.window({
    width = 28,
    height = 3,
    border = "rounded",
    title = " api ",
    enter = true,
    dim = 0.5,
  })
  local pview = Mochi.view(pop, { snap = true, hide_cursor = true })

  local function close()
    pview:destroy()
    pop:close()
  end
  local function choose(value)
    status(value) -- the parent updates by itself
    close()
  end

  pview:render(m.block({
    m.button({
      " Restart",
      on_press = function()
        choose("restarted")
      end,
    }),
    m.button({
      " Stop",
      on_press = function()
        choose("stopped")
      end,
    }),
  }))
  pop:map("n", "q", close, { desc = "cancel" })
  pop:map("n", "s", function()
    choose("stopped")
  end, { desc = "stop the service" })
end

win:map("n", "<CR>", open_actions, { desc = "actions for the service" })
```

# Popup over a dimmed screen

A second window, with its own view, over the first. `dim` darkens everything
under it. Close it from its own keys.

```lua
local m = require("mochi")

local function open_actions(name)
  local pop = Mochi.window({
    width = 32,
    height = 5,
    border = "rounded",
    title = " " .. name .. " ",
    title_pos = "center",
    enter = true,
    dim = 0.5,
  })
  local view = Mochi.view(pop, { snap = true })

  local function close()
    view:destroy()
    pop:close()
  end

  local function action(label, run)
    return m.button({
      on_press = function()
        close()
        run()
      end,
      " " .. label,
    })
  end

  view:render(m.block({
    action("Restart", function()
      vim.notify("restart " .. name)
    end),
    action("Stop", function()
      vim.notify("stop " .. name)
    end),
    action("Remove", function()
      vim.notify("remove " .. name)
    end),
  }))
  pop:map("n", "q", close, { desc = "close" })
end

open_actions("api")
```

With `snap = true` the cursor stays on the buttons, `j` and `k` move between
them and `<CR>` presses.

# A start screen centered in the window

A screen of a few rows as a centered column, with actions as rows that carry
their key, as the hints in `design.md` suggest. Rows that
open and actions are buttons, so `snap` keeps the cursor on them alone and
`<CR>` presses the one under it. A selected row has one cell of room at each
end: the bar on the left, a space after its hint or key on the right.

```lua
local m = require("mochi")

local recent = { "~/notes/todo.md", "~/projects/api/main.go", "~/.config/nvim/init.lua" }
local actions = {
  { key = "n", label = "New file", run = function() vim.cmd("enew") end },
  { key = "f", label = "Find file", run = function() vim.notify("find a file") end },
}

local win = Mochi.window({
  position = "float",
  width = 0,
  height = 0,
  border = "none",
  minimal = true,
  enter = true,
  backdrop = false,
})
-- `snap` keeps the cursor on buttons, the first one hovered on open: headings
-- and hints are skipped, and `<CR>` presses the button under it.
local view = Mochi.view(win, { hide_cursor = true, snap = true })

-- A row that opens is a button. Hovered, it is raised and says what it does.
local function Item(path)
  local hovered = m.signal(false)
  return m.button({
    width = "full",
    on_press = function()
      vim.cmd.edit(vim.fn.expand(path))
    end,
    on_hover = hovered,
    style = function()
      return hovered() and "MochiSelected" or nil
    end,
    m.flex({
      m.inline({
        function()
          return hovered() and "▎" or " "
        end,
        style = function()
          return hovered() and "MochiSelectedBar" or nil
        end,
      }),
      m.block({ path, grow = 1, basis = 0 }),
      m.inline(function()
        return hovered() and "› open " or ""
      end, "MochiMuted"),
    }),
  })
end

-- An action is a row of the screen, with its key on it.
local function Action(a)
  local hovered = m.signal(false)
  win:map("n", a.key, a.run, { desc = a.label })
  return m.button({
    width = "full",
    on_press = a.run,
    on_hover = hovered,
    style = function()
      return hovered() and "MochiSelected" or nil
    end,
    m.flex({
      justify = "between",
      padding_left = 1,
      padding_right = 1,
      m.inline("+ " .. a.label),
      -- Text on every row, a chip on the selected one only.
      m.inline({
        " " .. a.key .. " ",
        style = function()
          return hovered() and "MochiKey" or "MochiTitle"
        end,
      }),
    }),
  })
end

local column = {
  m.block({ "Welcome back", style = "MochiTitle", padding_bottom = 1 }),
  m.block({ "Recent", style = "MochiMuted" }),
}
for _, path in ipairs(recent) do
  column[#column + 1] = Item(path)
end
column[#column + 1] = m.block({ "Actions", style = "MochiMuted", padding_top = 1 })
for _, a in ipairs(actions) do
  column[#column + 1] = Action(a)
end

-- A few rows are a column of their own width, centered in the window both ways.
view:render(m.flex({
  direction = "column",
  justify = "center",
  align = "center",
  height = function()
    return view:rows()
  end,
  m.block({
    width = function()
      return math.min(56, view:columns() - 4)
    end,
    column,
  }),
}))

win:map("n", "q", function()
  view:destroy()
  win:close()
end, { desc = "close" })
```

`width = "full"` makes a button as wide as its column; give it no `padding`,
which would add to that width, and pad what is inside instead. `align = "center"`
centers the column only when it has a width of its own: an `auto` one fills
the window.

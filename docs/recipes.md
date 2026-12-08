# mochi.nvim recipes

Patterns for the UIs people ask for most. Each code block is complete: it
creates its own window and view, and runs as it is with `:luafile` or `:lua`. Copy one and change it.

The blocks are run by `tests/test_skill_examples.lua`, so they do what they
say. The common patterns come first, and the ones with a trap, which cost time
the first time, follow. For a whole app in one file, read `skills/mochi/example.lua`.

Contents: full-screen app · card with a title · list moved with keys ·
buttons focused with keys · a list with a details panel · toast · live data from a timer · pages that slide ·
one line that ends in an ellipsis · border that lights up · popup over a
dimmed screen · animated progress bar · footer pinned to the bottom ·
a start screen centered in the window · a picker to find a file ·
open on startup without a file ·
fullscreen for one panel · a popup that changes its parent ·
a dialog drawn over the content ·
a line cursor and a range of lines · a canvas animation inside a layout ·
live data from a command · entrances one after another ·
a panel that opens and closes · rows that come and go ·
a toast that slides in · colors from the colorscheme · check a UI without looking at it

## Full-screen app

A float as big as the editor. `0` fills all columns and the editor height
(leaving the command line on Neovim 0.12+), so the UI covers whatever is under
it. `hide_cursor` is for views that show their own selection, and
`press_key = false` frees `<CR>` when you bind it yourself.

```lua
local m = require("mochi")

local win = Mochi.window({
  position = "float",
  width = 0,
  height = 0,
  border = "none",
  minimal = true,
  enter = true,
  backdrop = false,
})
local view = Mochi.view(win, { hide_cursor = true, press_key = false })

view:render(m.block({
  padding = { 1, 2 },
  m.block("My app", "Title"),
  m.block("? keys · q close", "MochiFaint"),
}))

-- The view first, then the window (SKILL.md, Pitfalls).
win:map("n", "q", function()
  view:destroy()
  win:close()
end, { desc = "close" })
```

Count the rows: content taller than the window is cut off at the bottom, so
the last row is the one that goes missing. A border adds two
rows and two columns.

## Card with a title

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

local win = Mochi.window({ width = 40, height = 8, border = "rounded", footer = " ? keys · q close ", footer_pos = "right", enter = true })
Mochi.view(win):render(m.block({
  Card("Projects", {
    m.block("mochi.nvim"),
    m.block("dotfiles"),
  }),
}))
```

## List moved with keys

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
  end, { desc = "down" })
  m.use_key("k", function()
    move(-1)
  end, { desc = "up" })
  m.use_key("<CR>", function()
    props.on_select(props.items[selected()])
  end, { desc = "open" })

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

local win = Mochi.window({ width = 30, height = 6, border = "rounded", footer = " ? keys · q close ", footer_pos = "right", enter = true })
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

## Buttons focused with keys

A button runs `on_press` when it is clicked or pressed with `<CR>` under the
cursor. To focus one from a key, keep the focus in a signal, style the button
from it, and bind the keys yourself: there is no call that moves focus to an
element.

```lua
local m = require("mochi")

local items = {
  { key = "f", label = "Files" },
  { key = "g", label = "Git" },
  { key = "d", label = "Docker" },
}
local focus = m.signal(1)

local function open(i)
  vim.notify("open " .. items[i].label)
end

local buttons = {}
for i, item in ipairs(items) do
  buttons[i] = m.button({
    on_press = function()
      focus(i)
      open(i)
    end,
    style = function()
      return focus() == i and "Visual" or "CursorLine"
    end,
    padding = { 0, 1 },
    m.inline(item.label .. " "),
    m.inline(item.key, "Special"),
  })
end

local win = Mochi.window({ width = 44, height = 3, border = "rounded", footer = " ? keys · q close ", footer_pos = "right", enter = true })
local view = Mochi.view(win, { hide_cursor = true, press_key = false })
view:render(m.flex({ gap = 2, buttons }))

for i, item in ipairs(items) do
  win:map("n", item.key, function()
    focus(i)
  end, { desc = "focus " .. item.label })
end
win:map("n", "l", function()
  focus(focus() % #items + 1)
end, { desc = "next button" })
win:map("n", "h", function()
  focus((focus() - 2) % #items + 1)
end, { desc = "previous button" })
win:map("n", "<CR>", function()
  open(focus())
end, { desc = "open" })
```

## A list with a details panel

The list on the left, what the selected row holds on the right: the shape of
a git log, a list of containers or of tests. The rows are buttons in a `snap`
view, so `j`, `k`, a click and `<CR>` come with it. Each row's `on_hover`
writes the selection to one signal, the rows and the panel read it, and moving
the cursor shows the next row's details. `<CR>` presses the row under the
cursor. When the details cost a command to get, load them in `on_press`
instead, as *Live data from a command* does, and show a loader meanwhile.

```lua
local m = require("mochi")

local commits = {
  { hash = "9606e64", subject = "fix(ci): keep pull_request_target for forks", when = "2 hours ago", files = { "M .github/workflows/labels.yml" } },
  { hash = "c07b4f9", subject = "fix(ci): label pull requests on pull_request", when = "3 hours ago", files = { "M .github/workflows/labels.yml" } },
  { hash = "c077430", subject = "docs: contributing guide and pull request template", when = "yesterday", files = { "A CONTRIBUTING.md", "A .github/pull_request_template.md" } },
}
local selected = m.signal(1)

local win = Mochi.window({ width = 90, height = 7, border = "rounded", title = " git log ", footer = " ? keys · q close ", footer_pos = "right", enter = true })
-- `snap` keeps the cursor on the rows and hovers the first one on open.
local view = Mochi.view(win, { hide_cursor = true, snap = true })

local function Row(i, c)
  local function on()
    return selected() == i
  end
  return m.button({
    width = "full",
    on_hover = function(hovered)
      if hovered then
        selected(i)
      end
    end,
    on_press = function()
      vim.notify("checkout " .. c.hash)
    end,
    style = function()
      return on() and "MochiSelected" or nil
    end,
    m.flex({
      gap = 1,
      m.inline({
        function()
          return on() and "▎" or " "
        end,
        style = function()
          return on() and "MochiSelectedBar" or nil
        end,
      }),
      m.inline(c.hash, "MochiAccent"),
      -- The subject takes the rest of the row and ends in "…" when it is long.
      m.block({
        c.subject,
        grow = 1,
        basis = 0,
        white_space = "nowrap",
        overflow_x = "hidden",
        text_overflow = "…",
      }),
      m.inline(c.when .. " ", "MochiMuted"),
    }),
  })
end

local rows = {}
for i, c in ipairs(commits) do
  rows[i] = Row(i, c)
end

-- The panel reads the selection: only it lays out again when the row changes.
local function Details()
  return function()
    local c = commits[selected()]
    local out = {
      m.block(c.subject, "MochiStrong"),
      m.block(c.hash .. " · " .. c.when, "MochiMuted"),
      m.newl(),
    }
    for _, file in ipairs(c.files) do
      out[#out + 1] = m.block({ file, white_space = "nowrap", overflow_x = "hidden", text_overflow = "…" })
    end
    return out
  end
end

view:render(m.grid({
  columns = { "3fr", "2fr" },
  gap = { 0, 2 },
  -- `overflow_x = "hidden"` keeps a long subject from widening its column.
  m.block({ overflow_x = "hidden", rows }),
  m.block({ overflow_x = "hidden", Details() }),
}))

win:on("WinClosed", function()
  view:destroy()
end, { win = true })
```

## Toast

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

local win = Mochi.window({ width = 40, height = 6, border = "rounded", footer = " ? keys · q close ", footer_pos = "right", enter = true })
local view = Mochi.view(win)
view:render(App())

win:map("n", "q", function()
  view:destroy()
  win:close()
end, { desc = "close" })
```

## Live data from a timer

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

local win = Mochi.window({ width = 30, height = 3, border = "rounded", footer = " ? keys · q close ", footer_pos = "right", enter = true })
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

## Pages that slide

`m.motion.slide` shows the page for a key and slides when the key changes. The
old page unmounts when it is gone, so its keys and timers stop with it. Each
page fills the width of the slide, which clips them as they move. Pages turn
on `<Tab>` and `<S-Tab>`, never on `h`/`l`, which keep moving the cursor
(`design.md` section 6).

```lua
local m = require("mochi")

local pages = { "Overview", "Details", "Settings" }
local page = m.signal(1)

local win = Mochi.window({ width = 40, height = 6, border = "rounded", footer = " <Tab> next page · ? keys · q close ", footer_pos = "right", enter = true })
Mochi.view(win, { hide_cursor = true }):render(m.block({
  m.motion.slide(page, function(i)
    return m.block({
      padding = { 1, 2 },
      m.block(pages[i], "Title"),
      m.block(("page %d of %d"):format(i, #pages), "Comment"),
    })
  end, { duration = 250 }),
}))

-- Pages are not a motion: `h` and `l` keep moving the cursor.
win:map("n", "<Tab>", function()
  page(page() % #pages + 1)
end, { desc = "next page" })
win:map("n", "<S-Tab>", function()
  page((page() - 2) % #pages + 1)
end, { desc = "previous page" })
```

## One line that ends in an ellipsis

Text that must not wrap, in a row with other things. The text needs `nowrap`,
`overflow_x = "hidden"` on its own box, which also lets the flex item shrink
below its text, and a share of the row with `grow` and `basis = 0`. Without
`hidden` the text keeps its full width and pushes what follows it out of the
row. If these rows live inside a flex card in a multi-column layout, give the
outer flex item `min_width = 0` (or `overflow_x = "hidden"`) too so the card
does not expand past the window.

```lua
local m = require("mochi")

local win = Mochi.window({ width = 40, height = 3, border = "rounded", footer = " ? keys · q close ", footer_pos = "right", enter = true })
Mochi.view(win):render(m.flex({
  gap = 1,
  m.inline("MKP-142", "Identifier"),
  m.block({
    "A very long title that does not fit in the row at all",
    grow = 1,
    basis = 0,
    white_space = "nowrap",
    overflow_x = "hidden",
    text_overflow = "…",
  }),
  m.inline("IN PROG", "DiffChange"),
}))
```

## Border that lights up

`border`, `border_sides` and `border_style` all take functions. Changing
`border_style` repaints the border in place without laying the box out again.

```lua
local m = require("mochi")

local lit = m.signal(false)

local win = Mochi.window({ width = 30, height = 5, enter = true })
Mochi.view(win):render(m.block({
  border = "rounded",
  border_style = function()
    return lit() and "Title" or "FloatBorder"
  end,
  padding = { 0, 1 },
  "content",
  m.block("t light · ? keys · q close", "MochiFaint"),
}))

win:map("n", "t", function()
  lit(not lit())
end, { desc = "light the border" })
```

## Popup over a dimmed screen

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
    footer = " ? keys · q close ",
    footer_pos = "right",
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

## Animated progress bar

`m.animated` is a number that moves to what you write to it, and reads like a
signal, so it goes straight to a `value`. Create it inside `m.component` so the
animation stops cleanly when the view is destroyed.

```lua
local m = require("mochi")

local Bar = m.component(function()
  local value = m.animated(0, { duration = 800, easing = "out_cubic" })
  value(0.7)

  return m.flex({
    gap = 1,
    m.progress({ value = value, width = 30, style = "DiffAdd", track = "CursorLine" }),
    m.inline(function()
      return ("%d%%"):format(math.floor(value() * 100 + 0.5))
    end),
  })
end)

local win = Mochi.window({ width = 40, height = 3, border = "rounded", footer = " ? keys · q close ", footer_pos = "right", enter = true })
local view = Mochi.view(win)
view:render(Bar())

win:map("n", "q", function()
  view:destroy()
  win:close()
end, { desc = "close" })
```

## Footer pinned to the bottom

A status bar that stays at the bottom of the window however short the content
is. Whether a screen shows keys at all is `design.md` section 6. `position = "absolute"` with `bottom = 0` measures from the box it sits in,
and a block is only as tall as its content, so give the root block the height
of the window. `height = "full"` does not do this.

```lua
local m = require("mochi")

local HEIGHT = 12
local win = Mochi.window({ width = 50, height = HEIGHT, border = "rounded", footer = " ? keys · q close ", footer_pos = "right", enter = true })
local view = Mochi.view(win)

view:render(m.block({
  height = HEIGHT, -- as tall as the window; use function() return view:rows() end for a full-screen one
  m.block("Inbox", "Title"),
  m.block("3 new messages", "Comment"),
  m.block({
    position = "absolute",
    bottom = 0,
    left = 0,
    right = 0,
    style = "StatusLine",
    padding = { 0, 1 },
    "3 new    synced 2 min ago",
  }),
}))

win:map("n", "q", function()
  view:destroy()
  win:close()
end, { desc = "close" })
```

## A start screen centered in the window

The layout `design.md` gives a screen of a few rows: a centered column
(section 3), actions as rows with their key on them (section 6). Rows that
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
-- What closes says how, and `?` lists every key, the actions' included.
column[#column + 1] = m.block({ "? keys · q close", style = "MochiFaint", padding_top = 1 })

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

## A picker to find a file

`Mochi.picker` takes the items and calls `on_select` with the `value` of the
one chosen. For files, list them once with `vim.fs.dir`, skipping hidden
folders and build output, and stop at a limit so a large tree cannot hold up
the editor.

```lua
local SKIP = { [".git"] = true, node_modules = true, target = true }

local function files(limit)
  local out = {}
  for path, kind in vim.fs.dir(".", {
    depth = 6,
    skip = function(dir)
      return not SKIP[vim.fs.basename(dir)] and not vim.startswith(vim.fs.basename(dir), ".")
    end,
  }) do
    if kind == "file" then
      out[#out + 1] = { label = path, value = path }
      if #out >= limit then
        break
      end
    end
  end
  table.sort(out, function(a, b)
    return a.label < b.label
  end)
  return out
end

Mochi.picker({
  title = "Find file",
  items = files(2000),
  on_select = function(path)
    vim.cmd.edit(vim.fn.fnameescape(path))
  end,
})
```

## Open on startup without a file

A start screen opens when Neovim starts with nothing to edit: no file argument,
no text read from stdin, no session restored. Check that once Neovim has
started. A plugin loaded later, such as one lazy-loaded or sourced by hand, has
missed `VimEnter`, so check at once then.

```lua
local m = require("mochi")

local function open()
  local win = Mochi.window({ width = 40, height = 3, border = "rounded", footer = " ? keys · q close ", footer_pos = "right", enter = true })
  local view = Mochi.view(win)
  view:render(m.block({ "Good morning", style = "MochiTitle", padding = { 0, 1 } }))
  win:on("WinClosed", function()
    view:destroy()
  end, { win = true })
end

--- Whether Neovim started on one empty buffer, with nothing to edit.
local function started_empty()
  if vim.fn.argc() > 0 then
    return false
  end
  local buf = vim.api.nvim_get_current_buf()
  return vim.api.nvim_buf_get_name(buf) == ""
    and vim.bo[buf].buftype == ""
    and not vim.bo[buf].modified
    and vim.api.nvim_buf_line_count(buf) == 1
    and vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] == ""
end

local function open_if_empty()
  if started_empty() then
    open()
  end
end

if vim.v.vim_did_enter == 1 then
  open_if_empty()
else
  vim.api.nvim_create_autocmd("VimEnter", { once = true, callback = open_if_empty })
end
```

Give the user a command too, such as `:Dashboard`, to open it again later.

## Fullscreen for one panel

Show a panel big, and the screen as it was when you leave. Keep a signal for
the mode and let `m.show` pick the layout: the state of the app lives outside
both, so nothing is lost when it switches.

```lua
local m = require("mochi")

local full = m.signal(false)

local function Files()
  return m.block({
    width = 24,
    border = "rounded",
    padding = { 0, 1 },
    m.block("Files", "Title"),
    m.block("init.lua"),
    m.block("plugins.lua"),
  })
end

local function Logs(count)
  local rows = {}
  for i = 1, count do
    rows[i] = m.block(("12:00:%02d  request ok"):format(i), "Comment")
  end
  return m.block({
    grow = 1,
    border = "rounded",
    padding = { 0, 1 },
    m.block("Logs", "Title"),
    rows,
  })
end

local win = Mochi.window({ width = 70, height = 12, border = "rounded", footer = " f one panel · ? keys · q close ", footer_pos = "right", enter = true })
Mochi.view(win):render(m.show(full, Logs(8), m.flex({ gap = 1, Files(), Logs(3) })))

win:map("n", "f", function()
  full(not full())
end, { desc = "one panel or both" })
```

## A popup that changes its parent

The popup is a window and a view of its own, and what it decides goes to the
parent through a signal the parent already reads. Close the popup's view,
then its window. The parent frees `<CR>` with `press_key = false`.

```lua
local m = require("mochi")

local status = m.signal("running")

local win = Mochi.window({ width = 40, height = 5, border = "rounded", footer = " ? keys · q close ", footer_pos = "right", enter = true })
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
    footer = " s stop · q close ",
    footer_pos = "right",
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
  pop:map("n", "q", close, { desc = "close" })
  pop:map("n", "s", function()
    choose("stopped")
  end, { desc = "stop" })
end

win:map("n", "<CR>", open_actions, { desc = "actions" })
```

## A dialog drawn over the content

A box over the content, `position = "absolute"` with a border, can act as a
window of its own inside one Neovim window: a confirm, a form, a menu. It is
a fake window, so it follows the rules of a real one (`design.md` section 6):
its keys are `m.use_key` with a `desc`, they last while it is mounted and take
over the screen's own keys meanwhile, its `q` closes it and says so on its
last row, and its `?` lists its own keys with `win:help`, not those of the
screen under it.

```lua
local m = require("mochi")

local asking = m.signal(false)
local status = m.signal("running")

local win = Mochi.window({ width = 44, height = 9, border = "rounded", footer = " r restart · ? keys · q close ", footer_pos = "right", enter = true })
local view = Mochi.view(win, { hide_cursor = true })

local Dialog = m.component(function()
  local keys = {
    { "y", "restart", function()
      status("restarted")
      asking(false)
    end },
    { "q", "cancel", function()
      asking(false)
    end },
  }
  local lhs = { "?" }
  for _, key in ipairs(keys) do
    m.use_key(key[1], key[3], { desc = key[2] })
    lhs[#lhs + 1] = key[1]
  end
  m.use_key("?", function()
    win:help({ title = "Restart api?", keys = lhs })
  end, { desc = "show the keys" })

  return m.block({
    position = "absolute",
    top = 1,
    left = 4,
    z = 10,
    border = "rounded",
    padding = { 0, 1 },
    style = "MochiSurface",
    m.block("Restart api?", "MochiTitle"),
    m.block("It drops the open connections.", "MochiMuted"),
    m.block({ margin_top = 1, "y restart · ? keys · q cancel", style = "MochiFaint" }),
  })
end)

view:render(m.block({
  position = "relative",
  height = "full",
  padding = { 0, 1 },
  m.block({ m.inline("api is "), m.inline(status, "String") }),
  m.show(asking, Dialog),
}))

win:map("n", "r", function()
  asking(true)
end, { desc = "restart" })
win:map("n", "q", function()
  view:destroy()
  win:close()
end, { desc = "close" })
asking(true)
```

While the dialog is open its `q` and `?` win over the window's own, and once
it unmounts `q` closes the window again and `?` lists the window's keys.

## A line cursor and a range of lines

A cursor that moves line by line, `v` to start a selection, and a note shown
under the last line of it. Every row reads the signals in its `style`, so
moving the cursor restyles two rows and lays nothing out. A selection is only
an anchor and the cursor: the range is whatever is between them.

```lua
local m = require("mochi")

local lines = {
  "local function take(now)",
  "  tokens = tokens + now - last",
  "  last = now",
  "  return tokens >= 1",
  "end",
}

local cursor = m.signal(1)
local anchor = m.signal(nil) -- where the selection started, while there is one
local notes = m.signal({}) -- { to = the last line, label = "2–3", text = "..." }

local function range()
  local from = anchor() or cursor()
  return math.min(from, cursor()), math.max(from, cursor())
end

local function note_at(i)
  for _, note in ipairs(notes()) do
    if note.to == i then
      return note
    end
  end
end

local rows = {}
for i, text in ipairs(lines) do
  rows[i] = m.block({
    m.block({
      style = function()
        local lo, hi = range()
        if anchor() and i >= lo and i <= hi then
          return "Visual"
        end
        return cursor() == i and "CursorLine" or nil
      end,
      m.inline(("%2d  "):format(i), "Comment"),
      m.inline(text),
    }),
    m.show(
      function()
        return note_at(i) ~= nil
      end,
      m.block({
        margin_left = 4,
        border = "rounded",
        border_style = "Special",
        padding = { 0, 1 },
        m.inline(function()
          local note = note_at(i)
          return note and ("lines " .. note.label .. ": " .. note.text) or ""
        end, "String"),
      })
    ),
  })
end

local win = Mochi.window({ width = 60, height = 14, border = "rounded", footer = " v range · c comment · ? keys · q close ", footer_pos = "right", enter = true })
Mochi.view(win, { hide_cursor = true }):render(m.block(rows))

win:map("n", "j", function()
  cursor(math.min(#lines, cursor() + 1))
end, { desc = "next line" })
win:map("n", "k", function()
  cursor(math.max(1, cursor() - 1))
end, { desc = "previous line" })
win:map("n", "v", function()
  anchor(anchor() == nil and cursor() or nil)
end, { desc = "start or end a range" })
win:map("n", "c", function()
  local lo, hi = range()
  local list = vim.deepcopy(notes())
  list[#list + 1] = { to = hi, label = lo .. "–" .. hi, text = "why not use math.min here?" }
  notes(list)
  anchor(nil)
end, { desc = "comment on the range" })
```

## A canvas animation inside a layout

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

local win = Mochi.window({ width = 30, height = 7, border = "rounded", footer = " ? keys · q close ", footer_pos = "right", enter = true })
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

## Live data from a command

Run a command, show what it prints, and run it again on a key. The callback of
`vim.system` runs outside the main loop, so schedule before writing signals. A
function child that returns elements is built again whenever what it reads
changes, which is what you want for output that is replaced as a whole. Kill
the job when the view goes.

```lua
local m = require("mochi")

-- Use { "git", "status", "--short" }, { "docker", "ps" } or any command.
local CMD = { "printf", "first\nsecond\nthird\n" }

local lines = m.signal({})
local loading = m.signal(true)
local job

local function refresh()
  if job then
    job:kill(15)
  end
  loading(true)
  job = vim.system(CMD, { text = true }, function(result)
    vim.schedule(function()
      lines(vim.split(vim.trim(result.stdout or ""), "\n", { plain = true }))
      loading(false)
    end)
  end)
end

local Output = m.component(function()
  refresh()
  m.on_cleanup(function()
    if job then
      job:kill(15)
    end
  end)
  return m.block({
    m.show(
      loading,
      m.block("running…", "Comment"),
      m.block(function()
        local rows = {}
        for i, line in ipairs(lines()) do
          rows[i] = m.block(line)
        end
        return rows
      end)
    ),
  })
end)

local win = Mochi.window({ width = 40, height = 6, border = "rounded", footer = " r refresh · ? keys · q close ", footer_pos = "right", enter = true })
local view = Mochi.view(win)
view:render(m.block({ padding = { 0, 1 }, m.block("Output", "Title"), Output() }))

win:map("n", "r", refresh, { desc = "refresh" })
win:map("n", "q", function()
  view:destroy()
  win:close()
end, { desc = "close" })
```

## Entrances one after another, and a number that counts up

Rows that appear one by one and a number that runs up to its value are a
signal written later, a little at a time. An `m.show` with a placeholder keeps
the row's height, so nothing jumps as the rows arrive. `m.animated` moves a
number towards what you write to it.

```lua
local m = require("mochi")

local ITEMS = { "Projects", "Pull requests", "Today" }

local shown = m.signal(0)
local sessions = m.animated(0, { duration = 900, easing = "out_cubic" })

local rows = {}
for i, item in ipairs(ITEMS) do
  rows[i] = m.show(function()
    return shown() >= i
  end, m.block(item), m.block(" "))
end

local win = Mochi.window({ width = 36, height = 7, border = "rounded", footer = " ? keys · q close ", footer_pos = "right", enter = true })
Mochi.view(win):render(m.block({
  padding = { 0, 1 },
  m.block({
    m.inline(function()
      return tostring(math.floor(sessions() + 0.5))
    end, "Number"),
    m.inline(" sessions this week"),
  }),
  rows,
}))

vim.defer_fn(function()
  sessions(1284)
end, 200)
for i = 1, #ITEMS do
  vim.defer_fn(function()
    shown(i)
  end, 250 * i)
end
```

## A panel that opens and closes

Any prop measured in cells can move instead of jumping: give the element a
`transition` and change the prop. `height = "auto"` moves too, to the height
of the content, as CSS `interpolate-size` lets it. `overflow_y = "clip"` hides
the rows that do not fit yet. `m.motion.collapse` is this, with the content
unmounted while it is closed.

```lua
local m = require("mochi")

local open = m.signal(false)

local win = Mochi.window({ width = 40, height = 8, border = "rounded", footer = " ? keys · q close ", footer_pos = "right", enter = true })
local view = Mochi.view(win, { hide_cursor = true })
view:render(m.block({
  padding = { 0, 1 },
  m.block({
    m.inline(function()
      return open() and "▾ " or "▸ "
    end, "Comment"),
    m.inline("Details", "Title"),
  }),
  m.block({
    -- `auto` is the height of the content; it moves there and back to 0.
    height = function()
      return open() and "auto" or 0
    end,
    overflow_y = "clip",
    transition = { height = 150 },
    m.block("Size     4.2 MB", "Comment"),
    m.block("Modified today", "Comment"),
    m.block("Owner    you", "Comment"),
  }),
  m.block("press <CR> to open", "NonText"),
}))

win:map("n", "<CR>", function()
  open(not open())
end, { desc = "open or close the details" })
win:map("n", "q", function()
  view:destroy()
  win:close()
end, { desc = "close" })
```

## Rows that come and go

`starting` is where a row `m.each` adds enters from, as CSS `@starting-style`,
and `leaving` is where a removed row goes before it unmounts: `m.each` keeps
it until it gets there. Rows of the first list do not play `starting`, so the
list does not move as it first appears. The same works in `m.show`.

```lua
local m = require("mochi")

local items = m.signal({ "apples", "bread", "coffee" })
local count = #items()

local win = Mochi.window({ width = 40, height = 10, border = "rounded", footer = " a add · d remove · ? keys · q close ", footer_pos = "right", enter = true })
local view = Mochi.view(win, { hide_cursor = true })
view:render(m.block({
  padding = { 0, 1 },
  m.block("a add · d remove the first", "Comment"),
  m.each(items, function(item)
    return m.block({
      height = "auto",
      overflow_y = "clip",
      -- New rows grow from no height, and removed ones shrink to none before
      -- they go, so the rows below move instead of jumping.
      transition = { height = 150, padding_left = 150 },
      starting = { height = 0, padding_left = 6 },
      leaving = { height = 0, padding_left = 6 },
      m.inline("• ", "Comment"),
      m.inline(item()),
    })
  end),
}))

win:map("n", "a", function()
  count = count + 1
  local next_items = vim.list_slice(items())
  next_items[#next_items + 1] = "item " .. count
  items(next_items)
end, { desc = "add a row" })
win:map("n", "d", function()
  items(vim.list_slice(items(), 2))
end, { desc = "remove a row" })
win:map("n", "q", function()
  view:destroy()
  win:close()
end, { desc = "close" })
```

## A toast that slides in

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

local win = Mochi.window({ width = 40, height = 6, border = "rounded", footer = " ? keys · q close ", footer_pos = "right", enter = true })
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

## Colors from the colorscheme

The shared `Mochi*` groups (`MochiTitle`, `MochiMuted`, `MochiKey`, ...)
follow the colorscheme by themselves. For groups of your own, use
`Mochi.util.theme`: it mixes them from the colorscheme, and defines them again
on the `ColorScheme` event, since a new colorscheme clears every highlight
group you defined.

```lua
local m = require("mochi")

-- `MochiBuild.Accent`, `MochiBuild.Key` and the other roles, plus a badge.
Mochi.util.theme("Build", function(p)
  return { Badge = { fg = p.base, bg = p.ok, bold = true } }
end)

local win = Mochi.window({ width = 30, height = 3, border = "rounded", footer = " ? keys · q close ", footer_pos = "right", enter = true })
Mochi.view(win):render(m.block({
  m.inline("Build ", "MochiBuild.Accent"),
  m.inline(" passing ", "MochiBuild.Badge"),
}))
```

## Check a UI without looking at it

You cannot see the screen, but every view draws into a Neovim buffer.
`Mochi.devkit.check()` reads it for you: `dump()` prints every open view line
by line, with its size, a warning for lines past its last row or right edge,
and the text under each highlight; `feed(keys)` types keys and applies the
updates; `leaks()` says what is still running once the UI has closed. Set a
realistic terminal size, open the UI, dump, feed keys, dump again.

Run it as *Verify and inspect your UI* in `SKILL.md` says. A module that is
not under a `lua/` folder on the runtimepath loads with `dofile(path)`, not
`require`.

```lua
local m = require("mochi")
local check = Mochi.devkit.check()

vim.o.columns, vim.o.lines = 100, 30
check.track_timers() -- before the UI opens, so leaks() counts its timers

-- The UI under test. A real script opens the user's module instead:
-- `require("ui.git_log").open()`, or `dofile(path).open()`.
local count = m.signal(0)
local win = Mochi.window({ position = "float", width = 30, height = 5, border = "rounded", footer = " + count · ? keys · q close ", footer_pos = "right", enter = true })
local view = Mochi.view(win)
view:render(m.block({
  padding = { 0, 1 },
  m.block({ m.inline("count: ", "Title"), m.inline(count, "Number") }),
  m.button({
    "[ add (+) ]",
    style = "Visual",
    on_press = function()
      count(count() + 1)
    end,
  }),
}))
win:map("n", "+", function()
  count(count() + 1)
end, { desc = "count up" })
win:map("n", "q", function()
  view:destroy()
  win:close()
end, { desc = "close" })

check.dump({ label = "initial" })
check.feed("+++")
check.dump({ label = "after +++" })

-- Close it, and nothing may be left running. Wait a frame first when the UI
-- used `m.loader` or `m.animated`: their clock stops on its next tick.
check.feed("q")
vim.wait(30, function()
  return false
end)
local left = check.leaks()
assert(left.views == 0 and left.animations == 0 and left.timers == 0, vim.inspect(left))
```

Headless Neovim differs from a terminal in a few ways the script has to allow
for:

- **Keys fire no `CursorMoved`,** and `snap` only moves the cursor onto a
  button on `CursorMoved`. `feed` fires one after its keys, which also runs
  `on_hover`, but only once: `feed("j")` three times, not `feed("jjj")`, which
  lands three rows down, button or not. Clicks are
  `view:click({ line = row, wincol = col }, "single" | "double")`, 1-based, as
  `getmousepos()` gives them.
- **Insert mode comes late, and each `feed` ends it.** `handle.focus({ insert = true })`
  on an `m.input` starts Insert mode when Neovim next waits for input, so keys
  sent at once from Lua are not typed yet: focus it with a key and type in the
  same call (`feed("/hello<Esc>")`), or send `i` first in it. A
  `Mochi.picker({ esc = "close" })` closes on the `InsertLeave` that ends each
  call: keep the default `esc = "normal"`, or send the picker's keys in one
  call; a second call starts in Normal mode, so begin it with `i`.
- **Resizes:** set `vim.o.columns, vim.o.lines`, fire
  `vim.api.nvim_exec_autocmds("VimResized", {})` and dump. Resizes are
  handled at most every `Mochi.view.RESIZE_MS` (40 ms), so wait about 60 ms
  before checking a second one.
- **Timers and animations** need time: `vim.wait(ms, function() return false end)`.

A mistake in a prop, such as an invalid `display` value, stops
`view:render` with an error and a traceback, so a script that reaches the dump
has rendered cleanly. `:checkhealth mochi` checks whether the engine loads,
and `:Mochi inspect` opens the live element-tree inspector inside Neovim.

# Check a UI without looking at it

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
local win = Mochi.window({ position = "float", width = 30, height = 5, border = "rounded", enter = true })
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

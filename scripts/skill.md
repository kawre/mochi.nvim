---
name: mochi
user-invocable: false
description: (mochi.nvim) Build reactive user interfaces inside Neovim with mochi.nvim - elements with CSS-like props (block, inline, button, flex, grid, text inputs), signals, views, floating windows and popups, animations, pickers and images. Use when writing, changing or debugging Lua code that calls require("mochi"), Mochi.view, Mochi.window, Mochi.picker or Mochi.animate, or when asked to build a UI, menu, dashboard, popup or picker in Neovim with mochi.nvim.
metadata:
  version: "{{version}}" # x-release-please-version
---

# mochi.nvim

For mochi.nvim {{version}}. <!-- x-release-please-version -->

A Neovim plugin for building reactive UIs: elements with CSS-like props, laid
out by an engine in Rust and drawn into a buffer, and signals that update only
the parts that read them.

## Before you build

Read the user's Neovim config (`vim.fn.stdpath("config")`) rather than start
Neovim against it, since `lazy.nvim` can install things on start. Then, in one
question to the user:

- If mochi is not installed, offer to add it and wait for a yes.
- If a plugin they have already does this (a dashboard, a picker, a git UI),
  name it and ask whether to keep both. Never uninstall anything yourself.
- Offer the styles in `design.md`, unless they already described the look.

A UI for their own Neovim goes in their config (`lua/ui/<name>.lua` with a
command or key to open it), never into an unrelated project. `setup.md` has
the install lines, the load check and the details.

## Mental model

```
signals -> elements (m.block, m.inline, ...) -> view:render() -> engine (Rust) -> buffer
```

- `local m = require("mochi")` gives the element constructors, signals and
  components. The global `Mochi` is there from startup, with no require,
  and loads modules on first use: `Mochi.window`, `Mochi.view`,
  `Mochi.picker`, `Mochi.animate`, `Mochi.util`, ...
- A **window** (`Mochi.window(opts)`) is a float or split with a buffer.
- A **view** (`Mochi.view(win, opts)`) draws elements into that window.
  Call `view:render(element)` once. After that the UI updates by itself when
  the signals it reads change. Do not render again to update it.

## Minimal example

```lua
local m = require("mochi")

local count = m.signal(0)

local win = Mochi.window({ width = 30, height = 5, border = "rounded", enter = true })
local view = Mochi.view(win)
-- `q` and `:q` close the window; the view goes with it (see Pitfalls).
win:on("WinClosed", function()
  view:destroy()
end, { win = true })

view:render(m.block({
  padding = { 0, 1 },
  m.block({ m.inline("Pressed "), m.inline(count, "Number"), m.inline(" times") }),
  m.button({
    "[ press me ]",
    margin_top = 1,
    style = "Special",
    on_press = function()
      count(count() + 1)
    end,
  }),
}))
-- A click or <CR> presses the button.
```

## Start from a recipe

All code in this skill is for reference only: it shows how the API works, not
how a UI should look. Take the mechanism from a recipe, and the look from
`design.md` and what the user asked for. `recipes/README.md` lists the recipes
by what you are building; each one runs as it is, so start from it rather than
from props one at a time. `example.lua` is a whole multi-pane app in one file.

## The API at a glance

`m.<tag>(props, style?)` builds an element: the list part of `props` holds
its children, the keys are props (`m.block("text")` and
`m.inline("text", "HlGroup")` for short). A child can be a string, a number,
an element, a list, or a **function** (a signal too), re-read alone when the
signals it reads change. Any prop can be a function the same way.

| Area | What there is |
| --- | --- |
| Tags, all of them | `m.block`, `m.inline`, `m.button`, `m.flex`, `m.grid`, `m.code`, `m.newl`, `m.fragment`, `m.input`, `m.canvas`, `m.image`. Any other `m.` name, such as `m.text`, `m.vflex` or `m.scope`, is an error. |
| Props | box (`width`, `height`, `padding`, `margin`, `border`, `overflow`, `text_overflow`, `white_space`), flex and grid (`direction`, `justify`, `align`, `gap`, `grow`, `columns`), `position` and `inset`, `style`, `on_press`, `on_hover`, `snap` |
| Keys and selection | a `snap` view of buttons, `m.use_key`, `win:map`: which to use is in `api.md` |
| Text input | `m.input`: edited with Vim's own keys; `value` signal, `on_submit`, `placeholder` |
| Reactivity | `m.signal`, `m.memo`, `m.effect`, `m.on_cleanup`, `m.untrack`; `scope` and `dispose` on `require("mochi.reactive")` |
| Components | `m.component`, `m.each`, `m.show`, `m.use_view`, `m.use_key`, `m.provide`, `m.inject`, `Mochi.list` |
| Windows | `Mochi.window` (floats, splits by `position`, `dim`), `Mochi.view`, `Mochi.layout` |
| Motion | `transition`, `starting`, `leaving` on any element, `m.motion.collapse`, `m.motion.slide`, `m.animated`, `m.frames`, `Mochi.animate` |
| Loaders | `m.loader` (spinners by `name`), `m.progress` |
| Drawing | `m.canvas` (cells drawn each frame, `display = "block"`), `m.image` (with `alt`) |
| Picker | `Mochi.picker({ title, items = { { label, value } }, on_select })` |
| Colors | `Mochi.util.theme`, `Mochi.util.color`: see `design.md` |

## Verify it

Render it before you hand it back: every view draws into a real buffer, so a
headless run sees the exact frame. Use `Mochi.devkit.check()` (`dump`, `feed`,
`leaks`); `recipes/check-a-ui-without-looking-at-it.md` is the whole script.
Run it against the user's config, or with `-u NONE --cmd 'set rtp+=.'` in a
plugin repository, through `xpcall` and `cquit` so a failed `assert` exits
non-zero (`luafile` exits 0 on errors). Check `80x24` and a large size, press
every key it binds, close it and expect `leaks()` all zero. Then look at it
once with `Mochi.devkit.screenshot` (`design.md`). In a live Neovim,
`:Mochi inspect` shows the element tree and box model.

## Pitfalls

- **`<CR>` presses, like a click**: the view binds it to `view:press()`. Change
  it with `press_key`, or let a component's `m.use_key("<CR>", ...)` take it.
- **`width` and `height` are the content box**: padding and border go around
  them, so `width = "full"` with padding bleeds past its parent.
- **Closing a window does not stop its view.** `q` and `:q` close a
  `Mochi.window`; destroy the view on
  `win:on("WinClosed", function() view:destroy() end, { win = true })`, or its
  timers keep running.
- **A long line widens its column**: see *Text that fits* in `api.md`.
- **The API changes before 1.0**: `reference/migration.md` lists what broke.

If mochi itself seems wrong once your code is ruled out, say so in one line
and carry on; draft an issue only if the user asks.

## Files

Open only what you need.

| File | What is in it |
| --- | --- |
| `setup.md` | installing, checking it loads, where files go, overlapping plugins |
| `design.md` | styles, the `Mochi*` color groups, layout and key hints, screenshots |
| `recipes/` | one tested pattern per file, listed in `recipes/README.md` |
| `example.lua` | a whole app in one file |
| `api.md` | how each part is used, with its pitfalls, by section |
| `reference/` | every class, field and signature; `reference/README.md` maps them |

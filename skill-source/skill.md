---
name: mochi
user-invocable: false
description: Builds reactive user interfaces inside Neovim with mochi.nvim: elements with CSS-like props (block, inline, button, flex, grid, text inputs), signals, views, floating windows and popups, animations, pickers and images. Use when writing, changing or debugging Lua code that calls require("mochi"), Mochi.view, Mochi.window, Mochi.picker or Mochi.animate, or when asked to build a UI, menu, dashboard, popup or picker in Neovim with mochi.nvim.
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
`design.md` and what the user asked for. Each recipe runs as it is, so start
from one rather than from props one at a time, and open only the one you need.
`example.lua` is a whole multi-pane app in one file.

| You are building | Recipe |
| --- | --- |
| A screen that covers the editor | [Full-screen app](recipes/full-screen-app.md) |
| A box with a header | [Card with a title](recipes/card-with-a-title.md) |
| A list moved with `j`/`k`, `<CR>` on a row | [List moved with keys](recipes/list-moved-with-keys.md) |
| A row of buttons with their own keys | [Buttons focused with keys](recipes/buttons-focused-with-keys.md) |
| A list, and what the selected row holds beside it | [A list with a details panel](recipes/a-list-with-a-details-panel.md) |
| A message that comes and goes | [Toast](recipes/toast.md); [A toast that slides in](recipes/a-toast-that-slides-in.md) |
| A clock, stats, anything on a timer | [Live data from a timer](recipes/live-data-from-a-timer.md) |
| Output of a shell command | [Live data from a command](recipes/live-data-from-a-command.md) |
| Tabs or steps | [Pages that slide](recipes/pages-that-slide.md) |
| A name or path cut to fit | [One line that ends in an ellipsis](recipes/one-line-that-ends-in-an-ellipsis.md) |
| The focused card stands out | [Border that lights up](recipes/border-that-lights-up.md) |
| A menu of actions over the UI | [Popup over a dimmed screen](recipes/popup-over-a-dimmed-screen.md) |
| A popup whose answer changes the screen under it | [A popup that changes its parent](recipes/a-popup-that-changes-its-parent.md) |
| Progress | [Animated progress bar](recipes/animated-progress-bar.md) |
| A status line at the bottom | [Footer pinned to the bottom](recipes/footer-pinned-to-the-bottom.md) |
| A start screen, a dashboard, a short menu | [A start screen centered in the window](recipes/a-start-screen-centered-in-the-window.md); [Open on startup without a file](recipes/open-on-startup-without-a-file.md) |
| Find a file, pick an item | [A picker to find a file](recipes/a-picker-to-find-a-file.md) |
| One panel taking the whole screen | [Fullscreen for one panel](recipes/fullscreen-for-one-panel.md) |
| A cursor over lines of code, a range | [A line cursor and a range of lines](recipes/a-line-cursor-and-a-range-of-lines.md) |
| Drawing, a logo that moves | [A canvas animation inside a layout](recipes/a-canvas-animation-inside-a-layout.md) |
| Rows arriving on open, numbers counting up | [Entrances one after another, and a number that counts up](recipes/entrances-and-a-number-that-counts-up.md) |
| A section that opens and closes | [A panel that opens and closes](recipes/a-panel-that-opens-and-closes.md) |
| Rows added and removed | [Rows that come and go](recipes/rows-that-come-and-go.md) |
| Groups of your own from the colorscheme | [Colors from the colorscheme](recipes/colors-from-the-colorscheme.md) |
| A script that checks a UI headlessly | [Check a UI without looking at it](recipes/check-a-ui-without-looking-at-it.md) |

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

Every view draws into a real buffer, so a headless run sees the exact frame.
`Mochi.devkit.check()` reads it (`dump`, `feed`, `leaks`), and
[Check a UI without looking at it](recipes/check-a-ui-without-looking-at-it.md)
is the whole script. Run it against the user's config, or with
`-u NONE --cmd 'set rtp+=.'` in a plugin repository, through `xpcall` and
`cquit`, since `luafile` exits 0 even when the script fails.

```
- [ ] Dump at 80x24 and at a large size: no overflow, wrapping or warnings
- [ ] Feed every key it binds, and dump again
- [ ] Close it: leaks() is all zero
- [ ] Screenshot it once with Mochi.devkit.screenshot (design.md) and look
```

Fix what a step shows and run it again until the whole list passes. In a live
Neovim, `:Mochi inspect` shows the element tree and box model.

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
| `recipes/` | one tested pattern per file: the table above |
| `example.lua` | a whole app in one file |
| `api.md` | how each part is used, with its pitfalls, by section |
| `reference/migration.md` | the breaking changes of each release |

`reference/` has every class, field and signature, generated from the code:

| File | What is in it |
| --- | --- |
| `reference/elements.md` | `m.*` constructors and the props every element takes |
| `reference/reactive.md` | signals, memos, effects, scopes |
| `reference/view.md` | `Mochi.view`, `m.code`, `m.loader`, `m.progress` |
| `reference/window.md` | `Mochi.window`: floats, splits, keys, events |
| `reference/layout.md` | `Mochi.layout`: windows arranged in boxes |
| `reference/animate.md` | `Mochi.animate`, `transition`, `m.motion` |
| `reference/picker.md` | `Mochi.picker` |
| `reference/image.md` | `m.image` and its backends |
| `reference/misc.md` | `Mochi.util` (colors, theme), `Mochi.list`, logging |
| `reference/devkit.md` | `Mochi.devkit`: check, screenshot, inspector |

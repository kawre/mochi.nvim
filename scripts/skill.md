---
name: mochi
user-invocable: false
description: (mochi.nvim) Build reactive user interfaces inside Neovim with mochi.nvim - elements with CSS-like props (block, inline, button, flex, grid, text inputs), signals, views, floating windows and popups, animations, pickers and images. Use when writing, changing or debugging Lua code that calls require("mochi"), Mochi.view, Mochi.window, Mochi.picker or Mochi.animate, or when asked to build a UI, menu, dashboard, popup or picker in Neovim with mochi.nvim.
metadata:
  version: "{{version}}" # x-release-please-version
---

# mochi.nvim

For mochi.nvim {{version}}. <!-- x-release-please-version -->

A Neovim plugin for building reactive UIs. You describe the UI as elements
with CSS-like props. A layout engine in Rust lays them out and draws them into
a buffer. Signals update only the parts that read them.

## Before you build

Three checks, in the user's Neovim config (`vim.fn.stdpath("config")`, usually
`~/.config/nvim`: `init.lua` and `lua/plugins/`). Read the files; do not start
Neovim against the config yet, as `lazy.nvim` can clone missing specs and
write `lazy-lock.json`. With no config there (no `init.lua` or `init.vim`), or
inside a plugin repository, skip 1 and 3 and test with `-u NONE` as
**Verify** shows. `setup.md` has the details of each step.

1. **Is `mochi.nvim` installed?** If not, say so, offer to add it with the
   plugin manager the config uses (the line for each is in `setup.md`), and
   **wait for a yes before installing or writing UI code**. Once it is in,
   check that the plugin and its engine load (`setup.md`).
2. **Where do the files go?** A UI for the user's own Neovim goes in
   `<config>/lua/ui/<name>.lua` with a command or key to open it, even when
   asked from another repository; in a plugin, under `lua/<plugin>/ui/`. Never
   into an unrelated project.
3. **Does a plugin already do this?** A dashboard (`alpha-nvim`,
   `snacks.nvim`'s `dashboard`), a git UI, a file explorer, a picker. If one
   overlaps, **name the plugin and the feature, and ask whether to turn it off
   or keep both; wait for the answer.** Never uninstall anything yourself. If
   nothing overlaps, say nothing about it.

Ask everything you need in one question: installing mochi, an overlapping
plugin, and the style (*Design it*).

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

## Design it

Read `design.md` before the first screen; its section 0 is the style
question above.

## Start from a recipe

**All code in this skill is for reference only:** it shows how the API
works, not how a UI looks. Take the mechanism from a recipe and the look from
`design.md` and what the user asked for. Do not assemble a mechanism from
props one at a time: find its recipe in `recipes.md` (each runs as it is) and
change it. `example.lua` is a whole app in one file: read it once before
building one.

| You are building | Recipe (`## ` heading in `recipes.md`) |
| --- | --- |
| A screen that covers the editor | Full-screen app |
| A box with a header | Card with a title |
| A list moved with `j`/`k`, `<CR>` on a row | List moved with keys |
| A row of buttons with their own keys | Buttons focused with keys |
| A list, and what the selected row holds beside it | A list with a details panel |
| A message that comes and goes | Toast; A toast that slides in |
| A clock, stats, anything on a timer | Live data from a timer |
| Output of a shell command | Live data from a command |
| Tabs or steps | Pages that slide |
| A name or path cut to fit | One line that ends in an ellipsis |
| The focused card stands out | Border that lights up |
| A menu of actions over the UI | Popup over a dimmed screen |
| A popup whose answer changes the screen under it | A popup that changes its parent |
| A confirm, form or menu drawn inside the window, over the content | A dialog drawn over the content |
| Progress | Animated progress bar |
| A status line at the bottom | Footer pinned to the bottom |
| A start screen, a dashboard, a menu of a few rows | A start screen centered in the window; Open on startup without a file |
| Find a file, pick an item | A picker to find a file |
| One panel taking the whole screen | Fullscreen for one panel |
| A cursor over lines of code, a range | A line cursor and a range of lines |
| Drawing, a logo that moves | A canvas animation inside a layout |
| Rows arriving on open, numbers counting up | Entrances one after another, and a number that counts up |
| A section that opens and closes | A panel that opens and closes |
| Rows added and removed | Rows that come and go |
| Groups of your own from the colorscheme | Colors from the colorscheme |
| The check script | Check a UI without looking at it |

## The API at a glance

`m.<tag>(props, style?)` builds an element: the list part of `props` holds
its children, the keys are props (`m.block("text")` and
`m.inline("text", "HlGroup")` for short). A child can be a string, a number,
an element, a list, or a **function** (a signal too), re-read alone when the
signals it reads change. Any prop can be a function the same way.

`api.md` says how each part below is used, with examples: read its section
for what you are about to use. `reference/` has every field and signature.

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

## Verify and inspect your UI

Never hand back a UI you have not rendered. Every view draws into a real
buffer, so a headless script sees the exact frame, its highlights and what
keys do. Run it against the user's config, so plugins load (in a plugin repo
without a config, add `-u NONE --cmd 'set rtp+=.'`; never `nvim -l`):

```sh
nvim --headless -c 'lua local ok, err = xpcall(dofile, debug.traceback, "check.lua"); if not ok then print(err); vim.cmd.cquit() end' -c 'qa!'
```

`luafile` exits 0 even when the script fails; this exits 1, with the
traceback, so a failed `assert` is not taken for a pass.

`Mochi.devkit.check()` reads it for you (`dump`, `feed`, `leaks`): the recipe
*Check a UI without looking at it* is the whole script, and what headless
Neovim does differently.

1. Open it at `100x30` and at `80x24`, and read each dump for borders,
   alignment, spacing, truncation and warnings.
2. Drive it: every key it binds, then dump again.
3. Close it: `leaks()` is all zero.
4. Look at it once it works: a screenshot, as `design.md` section 9 says.

In a live Neovim, `:Mochi inspect` shows the element tree and box model.

## Pitfalls

The ones every UI meets. Those of one prop are in `api.md`, beside it.

- **`<CR>` presses, like a click.** The view binds it to `view:press()`. Choose
  other keys with `Mochi.view(win, { press_key = { "<CR>", "<Space>" } })`, or
  none with `press_key = false`. A component's `m.use_key("<CR>", ...)` takes it
  over while mounted. Do not bind `<CR>` to `view:press()` yourself.
- **`width` and `height` are the content box**, as in CSS
  `box-sizing: content-box`: padding and border go around them.
  `width = 8, padding = { 0, 2 }` takes 12 columns, and a border adds 2 to
  each axis. So `height = view:rows()` with vertical padding on the same box
  clips the bottom rows, and `width = "full"` with horizontal padding bleeds
  past its parent: leave those boxes at `"auto"`.
- **Closing a window does not stop its view.** Timers and `m.on_cleanup`
  callbacks keep running, and `view:unmount()` alone leaves the view registered
  in `Mochi.views`: call `view:destroy()`, then `win:close()`. `Mochi.window`
  closes on `q` by default, and `:q` closes it too, so on every window that
  hosts a view, modals included, destroy the view on
  `win:on("WinClosed", cleanup, { win = true })`.
- **The user never guesses a key.** Every key gets a `desc` (`win:map("n",
  "r", refresh, { desc = "refresh" })`, `m.use_key(lhs, fn, { desc = ... })`):
  `?` in every `Mochi.window` lists the keys with it. Every window that can
  close, popups and dialogs drawn over the content included, shows
  `? keys · q close` in its footer or on its last row. `h`/`j`/`k`/`l` only
  move. The rules are `design.md` section 6.
- **A long line widens its column.** Text that must stay on one line gets
  `white_space = "nowrap"`, `overflow_x = "hidden"` and `text_overflow = "…"`,
  and the card or column around it `overflow_x = "hidden"`: `api.md`,
  *Text that fits*.
- **The API changes between releases** before 1.0. When code written for
  another version does not work, `reference/migration.md` lists the breaking
  changes of each release.

## If mochi itself seems wrong

When mochi does something its docs say it should not (a wrong layout, an
error from inside `lua/mochi/`, a key or a frame that misbehaves):

1. First rule out your own code: check the call against `reference/` and
   `api.md`, and the version against `reference/migration.md`.
2. If it still looks like mochi, tell the user in one line, such as "This
   looks like a mochi.nvim bug: X does Y. I can write it up for the
   maintainers if you want." Then carry on with the task, working around it
   if you can. Do nothing more about it: no repro, no searching, no issue.
3. Only if the user asks, write a minimal repro (a script that runs with
   `nvim --clean`, the plugin on the runtimepath), with the output of
   `nvim --version`, the mochi version (the plugin manager's lock file, such
   as `lazy-lock.json`) and `:checkhealth mochi`, and draft an issue for
   https://github.com/kawre/mochi.nvim/issues: what you expected, what
   happened, the repro. Give the draft to the user to file. Never file it, or
   comment on GitHub, yourself.

## Reference

Read only the file for what you are working on.

| File | What is in it |
| --- | --- |
| `setup.md` | installing mochi, checking it loads, where files go, plugins that overlap |
| `design.md` | how a UI should look and feel: styles, the palette, layout, keys, motion, screenshots and a checklist |
| `recipes.md` | complete, tested patterns: the table above |
| `example.lua` | a whole app in one file |
| `api.md` | how each part is used, with examples, and the pitfalls of each |
| `reference/` | generated from the code: every class, field and signature; `reference/README.md` lists the classes in each file |
| `reference/migration.md` | the breaking changes of each release |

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
   plugin manager the config uses (lazy.nvim: `{ "kawre/mochi.nvim", version = "*" }`),
   and **wait for a yes before installing or writing UI code**. Once it is in,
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
  components. Requiring it also sets the global `Mochi`, which loads modules
  on first use: `Mochi.window`, `Mochi.view`, `Mochi.picker`,
  `Mochi.animate`, `Mochi.util`, ...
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

Before the first screen, agree on a style with the user: `design.md` section 0
offers five (Calm, Framed, Native, Bold, Vivid) with one line each. Ask once, with
any other question you have before building, unless they already described
the look or said not to ask; without someone to ask, pick the one that fits
and say which.

Before you design a screen, read `design.md`: how to make a UI functional and
striking rather than pale. It starts every UI from the `Mochi*` groups,
a palette mixed from the colorscheme (several background shades, one accent, a
color per state), and covers the order of importance, layout, symbols,
visible state and motion, with a checklist to finish with. It has no code to
copy, on purpose: design each screen for what the user asked for. Groups such as `Title` and `Comment` alone give flat text on one
background.

Iterate on layout and interactions with the headless text check script first.
Once the screen stands, use `Mochi.devkit.screenshot` as a final visual check
(1–3 key PNGs, not every tab or intermediate tweak) and inspect them yourself
before finishing (even in autonomous runs or when told not to ask); also show
the PNG to the user when the first screen stands and ask whether it is going
the right way unless they said not to ask. `design.md` says when and how.

## Start from a recipe

**All code in this skill is for reference only:** `recipes.md`,
`example.lua`, the examples here and in the reference show how the API works.
They are not designs. Do not let their layout, colors, symbols or words decide
how your UI looks; that comes from `design.md` and what the user asked for.

Use the recipes for how to build a piece, not for how it looks. Do not
assemble a mechanism from props one at a time: find the pattern in
`recipes.md` and change it: full-screen app, card with a title, list moved with
keys, buttons focused with keys, toast, live data from a timer, pages that
slide, a line that ends in an ellipsis, a border that lights up, a popup over a
dimmed screen, an animated bar, and a script that checks a UI without a
screen. Each is complete and runs as it is. The ones with a trap are worth
reading before you build something like them: a footer pinned to the bottom,
a start screen centered in the window,
fullscreen for one panel, a popup that changes its parent, a line cursor and a
range of lines, a canvas animation inside a layout, live data from a command,
entrances one after another, and colors from the colorscheme. `example.lua` is
a whole app in one file: read it once before building one.

## The API at a glance

`m.<tag>(props, style?)` builds an element: the list part of `props` holds
its children, the keys are props (`m.block("text")` and
`m.inline("text", "HlGroup")` for short). A child can be a string, a number,
an element, a list, or a **function** (a signal too), re-read alone when the
signals it reads change. Any prop can be a function the same way. Updates
apply on the next turn of the loop; `require("mochi.reactive").flush()`
applies them at once.

`api.md` says how each part below is used, with examples: read its section
for what you are about to use. `reference/` has every field and signature.

| Area | What there is |
| --- | --- |
| Tags, all of them | `m.block`, `m.inline`, `m.button`, `m.flex`, `m.grid`, `m.code`, `m.newl`, `m.fragment`, `m.input`, `m.canvas`, `m.image`. Any other `m.` name, such as `m.text` or `m.vflex`, is an error. |
| Props | box (`width`, `height`, `padding`, `margin`, `border`, `overflow`, `text_overflow`, `white_space`), flex and grid (`direction`, `justify`, `align`, `gap`, `grow`, `columns`), `position` and `inset`, `style`, `on_press`, `on_hover`, `snap` |
| Text input | `m.input`: edited with Vim's own keys; `value` signal, `on_submit`, `placeholder` |
| Reactivity | `m.signal`, `m.memo`, `m.effect`, `m.on_cleanup`, `m.untrack` |
| Components | `m.component`, `m.each`, `m.show`, `m.use_view`, `m.use_key`, `m.provide`, `m.inject`, `Mochi.list` |
| Windows | `Mochi.window` (floats, splits by `position`, `dim`), `Mochi.view`, `Mochi.layout` |
| Motion | `transition`, `starting`, `leaving` on any element, `m.motion.collapse`, `m.motion.slide`, `m.animated`, `m.frames`, `Mochi.animate` |
| Loaders | `m.loader` (spinners by `name`), `m.progress` |
| Drawing | `m.canvas` (cells drawn each frame, `display = "block"`), `m.image` (with `alt`) |
| Picker | `Mochi.picker({ title, items = { { label, value } }, on_select })` |
| Colors | `Mochi.util.theme`, `Mochi.util.color`: see `design.md` |

## Verify and inspect your UI

Never hand back a UI you have not rendered. Every view draws into a real
buffer, so a headless check script sees the exact frame, its highlights and
what keys do. Run it against the user's config, so plugins load:
`nvim --headless -c 'luafile /tmp/check_ui.lua' -c 'qa!'` (in a plugin repo
without a config: `-u NONE --cmd 'set rtp+=.'`; never `nvim -l`). The recipe
*Check a UI without looking at it* has the whole script, and what headless
Neovim does differently (keys that do not move `snap`, Insert mode that comes
late, resizes).

1. **Size the screen:** `vim.o.columns, vim.o.lines = 100, 30`, and `80, 24`.
2. **Print every view:** `require("mochi.reactive").flush()`, then each line of
   each view in `Mochi.views`. Read it for borders, alignment, spacing and
   truncation.
3. **Catch clipping:** more lines than the window has rows, or a line wider
   than it (`vim.fn.strdisplaywidth`).
4. **Check highlights:** `view:highlights()` gives
   `{ id, row, col, { end_col, hl_group } }` (0-based).
5. **Drive it:** keys with `nvim_feedkeys(..., "tx", false)`, one at a time,
   then flush and print again; clicks with `view:click({ line, wincol }, "single")`.
6. **Check cleanup:** after the close key, no `Mochi.views` left,
   `Mochi.animate.count() == 0`, no timers.
7. **Look at it once it works:**
   `require("mochi"); Mochi.devkit.screenshot({ script = ..., png = true, columns = 120, lines = 38, wait = 500 })`
   writes a PNG; open it and check it against `design.md`'s list, even with no
   one to show it to. One to three views (the main screen, `80x24`, a popup),
   not every tweak. Its child Neovim has none of the user's data under
   `-u NONE`, so have the script open the UI with a fixed sample.

In a live Neovim, `:Mochi inspect` shows the element tree and box model.

## Pitfalls

- **`<CR>` presses, like a click.** The view binds it to `view:press()`. Choose
  other keys with `Mochi.view(win, { press_key = { "<CR>", "<Space>" } })`, or
  none with `press_key = false`. A component's `m.use_key("<CR>", ...)` takes it
  over while mounted. Do not bind `<CR>` to `view:press()` yourself.
- **`width` and `height` are the content box.** Padding and border are added
  around both, as in CSS `box-sizing: content-box`. `width = 8, padding = { 0, 2 }`
  takes 12 columns; `height = 10, padding = { 1, 0 }` takes 12 rows (and a
  border adds 2 more to each axis). Do not set `height = view:rows()` together
  with vertical `padding` on the same root box, or the bottom rows will clip.
- **`text_overflow` needs the text cut off.** As in CSS, it marks single-line
  text where its width is cut off: give `white_space = "nowrap"` and
  `overflow_x = "hidden"`, or `"clip"` for a box whose width is fixed.
  `hidden` on either axis cuts off both and lets a flex item shrink.
- **`m.code({ lang = ... })` needs a tree-sitter parser for `lang`.** Without
  one installed on the runtimepath, it falls back silently to plain text in the
  `MochiCode` style.
- **The API changes between releases** before 1.0. When code written for
  another version does not work, `reference/migration.md` lists the breaking
  changes of each release.
- **Render once.** Change signals to update the UI. Do not call
  `view:render()` again for every change.
- **A view's window is drawn in `NormalFloat`**, through `MochiNormal`, even
  when it is a split.
- **The engine must be in place** (Neovim 0.10+): `:checkhealth mochi` says
  whether it loads, and `setup.md` how to get it.
- **Closing a window does not stop its view.** Timers and `m.on_cleanup`
  callbacks keep running, and `view:unmount()` alone leaves the view registered
  in `Mochi.views`: call `view:destroy()`, then `win:close()`. `Mochi.window`
  closes on `q` by default, and `:q` closes it too, so on every window that
  hosts a view, modals included, destroy the view on
  `win:on("WinClosed", cleanup, { win = true })`.
- **`m.each` rows keep what they were made with.** Read `item()` inside a
  function child, or a row shows its first value after the item changes.
- **`nowrap` text pushes the rest of its row out.** Give its box
  `overflow_x = "hidden"` and `text_overflow`, with `grow = 1, basis = 0`. In a
  nested layout (such as a card in a two-column flex row or a `"1fr"` grid
  column), give the card `min_width = 0` (or `overflow_x = "hidden"`) too:
  without it, a long line widens its column and the columns come out unequal.
- **Text at both ends of a row** (a title on the left, a clock on the right):
  `m.flex({ justify = "between", m.block({ title, white_space = "nowrap", overflow_x = "hidden", text_overflow = "ellipsis", grow = 1, basis = 0 }), m.block({ clock, white_space = "nowrap" }) })`.
  Without `nowrap`, two blocks side by side wrap each other's text. To push a
  single line to the right, put it in `m.flex({ justify = "end", ... })`.
- **Vertical margins collapse, as in CSS.** A first child's `margin_top`
  passes through a parent with no top padding or border, so in a root with
  `height = view:rows()` it pushes the whole root down: the buffer gets one
  line more than the window and the bottom row is cut off. Space the top with
  the root's `padding_top`, not a child's `margin_top`.
- **`width = "full"` plus horizontal `padding` overflows its container.**
  Because `width` is `content-box`, `m.button({ width = "full", padding = { 0, 1 } })`
  bleeds onto a parent's right border. Use `m.block` with default `width = "auto"`
  for padded full-width rows.
- **Timer callbacks run where most of the Neovim API is not allowed.** Wrap
  them in `vim.schedule_wrap` before writing a signal.
- **`snap = true` moves by columns.** `j`/`k` keep to the card the cursor is
  in, and `h`/`l` cross to the nearest button in the card beside it, so cards
  side by side need no keys of your own. After every frame a cursor on no
  button moves onto the nearest one in sight, hovered: on open, and when
  buttons come in later (loaded rows, an entrance). Do not move it there
  yourself.
- **Not every reactive helper is on `m`.** `scope` and `dispose` live on
  `require("mochi.reactive")`; `m.scope(...)` is an error, as is any other
  name `m` does not have.
- **`position = "absolute"` is placed against the nearest `position = "relative"`
  ancestor**, or the root when there is none, so give the card it belongs to
  `position = "relative"`. Its origin is that box's border box: inside a
  bordered parent, `top = 0` or `bottom = 0` sits on the border row (use `1`
  for inside the border). An `absolute` box clears what is under it (including
  its parent's background), so give it its own `style` when sitting on a
  colored surface; and inside a shrink-to-fit `absolute` box (such as a toast),
  cap text with `max_width` rather than `grow = 1, basis = 0` (which collapses
  its intrinsic width to 0). `overlay = true` is for `position = "fixed"`;
  `position = "absolute"` + `z` layers inside the buffer.

## Reference

Generated from the annotations in the code: every class, field and function
with its full signature. Read only the file for what you are working on;
`reference/README.md` lists the classes in each.

| File | What is in it |
| --- | --- |
| `recipes.md` | complete, tested patterns for the UIs asked for most |
| `design.md` | how a UI should look and feel: the palette, layout, motion and a checklist |
| `example.lua` | a whole app in one file |
| `setup.md` | installing mochi, checking it loads, where files go, plugins that overlap |
| `api.md` | how each part is used, with examples: tags, props, inputs, reactivity, components, windows, motion |
| `reference/elements.md` | `require("mochi")`, element constructors, every prop and its type |
| `reference/reactive.md` | signals, memos, effects, scopes |
| `reference/view.md` | `Mochi.view`, the cursor in it, the props of `m.code`, `m.loader`, `m.progress` |
| `reference/window.md` | `Mochi.window` and its options, backdrop, dim |
| `reference/animate.md` | `Mochi.animate`, easings |
| `reference/picker.md` | `Mochi.picker` |
| `reference/image.md` | images |
| `reference/layout.md` | `Mochi.layout`, boxes of windows |
| `reference/misc.md` | logging, `Mochi.list`, the palette and `Mochi.util` |
| `reference/devkit.md` | the inspector, screenshots of a UI, and the stress test |
| `reference/migration.md` | the breaking changes of each release, for code written against an older one |

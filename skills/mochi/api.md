# The API in prose

How each part of mochi.nvim is used, with short examples: the tags and their
props, text inputs, styles, reactivity, components, windows, motion, loaders,
canvas, images and the picker. `SKILL.md` lists what exists; this file says
how it works. Every class, field and signature is in `reference/`.

## Elements

`m.<tag>(props, style?)` builds an element. `props` is a table: its list part
holds the children and its keys are props. Shorthands: `m.inline("text")`,
`m.inline("text", "HlGroup")`, `m.block("text")`.

| Tag | What it is |
| --- | --- |
| `m.block` | Starts on a new line and takes the full width, like a CSS block |
| `m.inline` | A run of text in the line, like a CSS inline span |
| `m.button` | A block as wide as its content, interactive, pressed by `on_press` |
| `m.flex` | Flexbox, a row by default, `direction = "column"` for a column |
| `m.grid` | CSS grid, with `columns` and `rows` |
| `m.code` | Code, colored by tree-sitter when given `lang` (`display = "block"` for a block) |
| `m.newl` | An empty line |
| `m.fragment` | Children without a box of their own |
| `m.input` | A text input, edited with Vim's own keys (see Text input) |
| `m.canvas` | Cells you draw yourself, each frame (see Animation, loaders, canvas, images, picker) |
| `m.image` | An image, where the terminal can show one |

These are all the tags. Control flow and helpers (`m.each`, `m.show`,
`m.component`, `m.loader`, `m.progress`, `m.animated`, `m.frames`, `m.use_key`,
`m.use_view`) are in the sections below. Any other `m.` name, such as `m.vflex` or `m.text`, is
an error.

Children can be strings, numbers, elements, lists of them, or **functions**
(including signals). A function child is re-read when the signals it reads
change, and only that part updates.

Props (all of them are in `reference/elements.md` under `mochi.node.props`):

- Box: `width`, `height`, `min_*`, `max_*` (cells, `"auto"`, `"fit"`, `"full"`),
  `margin`, `padding` (one number, or CSS order such as `{ y, x }`),
  `border` (`"single"`, `"rounded"`, `"double"`, `"heavy"`, `"half"`),
  `border_style`, `border_sides`, `overflow`, `overflow_x`, `overflow_y`,
  `text_overflow`, `white_space`.
- Flex and grid: `direction`, `reverse`, `wrap`, `justify`,
  `align`, `align_self`, `gap`, `grow`, `shrink`, `basis`, `columns`, `rows`,
  `column`, `row`, `column_span`, `row_span`.
- Position: `position` (`"static"`, `"relative"`, `"absolute"`, `"fixed"`),
  `top`, `right`, `bottom`, `left`, `inset`, `z`, `overlay`.
- Look: `style` is a highlight group name, or a table of attributes such as
  `{ fg = "#ff0000", bold = true }`.
- Interaction: `on_press`, `click` (`"single"`, `"double"`, `false`),
  `on_hover(hovered)`, `interactive`, `snap`.
- **Any prop can be a function**, re-read when the signals it reads change:
  `style = function() return active() and "Visual" or nil end`.
- Some props are read once, when the element mounts, and take no function:
  `display`, `click`, `overlay`, `position = "fixed"`, `transition`,
  `starting` and `leaving`.

### Text input

`m.input` is a box like any other, with the props of `m.block`, that turns
into an editor when it is pressed (`<CR>` or a click). The user types with
Vim's own keys: Insert mode, motions, registers, counts.

```lua
local name = m.signal("")

m.block({
  m.input({
    value = name, -- a signal: it holds what is typed, and setting it changes the input
    placeholder = "Your name",
    border = "rounded",
    width = 30,
    focus_border_style = "MochiAccent",
    on_submit = function(value) vim.notify("Hello, " .. value) end,
  }),
  m.block(function() return "Typed: " .. name() end),
})
```

- `value` is a signal for an input you control, or a string to start from;
  `default_value` starts it without one. `on_change(value)` follows each edit.
- `on_submit(value)` runs on `<CR>`, `on_cancel(value)` on `<Esc>` or
  `<C-c>`. `esc = "blur"` makes one `<Esc>` leave the input. By default it
  goes to Normal mode inside it first.
- `placeholder`, `mask = true` for a password, `max_length`, `disabled`, and
  `white_space = "pre-wrap"` for several lines (`<C-CR>` submits there).
- `focus_style`, `focus_border_style`, `placeholder_style`, `disabled_style`
  and `cursor_style` style its states.
- `auto_focus = true` focuses it when it mounts. `ref = function(handle) end`
  gives a handle with `focus()`, `blur()`, `value()` and `set_cursor()`.

Every prop is in `reference/elements.md` under `mochi.input.props`.

## Styles and layout

- `style` is a highlight group name or a table such as `{ fg = "#ff0000" }`.
  Build your groups from the colorscheme, as `design.md` shows, so the UI
  follows it; the recipes use groups every colorscheme has (`Title`,
  `Comment`, `Visual`, `DiffAdd`) only to stay short.
- A child's style adds to its parent's: a child that sets only `fg` keeps the
  parent's `bg`; one that sets `bg` replaces it under its text.
- A full-screen float is `width = 0, height = 0`: every column and the full
  editor height (leaving the command line on Neovim 0.12+). Content taller than
  the window is cut off at the bottom, so count rows; a border adds two rows
  and two columns.
- Reserve the size of what appears later with `m.show(when, content,
  placeholder)`, so the layout does not jump.
- Always render and inspect your UI headlessly after writing or changing it:
  see *Verify and inspect your UI* in `SKILL.md`.

## Reactivity

```lua
local count = m.signal(0)   -- create
count()                     -- read (and subscribe, inside an effect or render)
count(5)                    -- write
count(function(n) return n + 1 end) -- update from the previous value

local double = m.memo(function() return count() * 2 end) -- cached, derived
m.effect(function() print(count()) end) -- runs again when count changes
m.on_cleanup(function() ... end)        -- when the owner unmounts
m.untrack(fn)                           -- read without subscribing
```

Updates are batched and applied on the next turn of the event loop. In tests,
call `require("mochi.reactive").flush()` to apply them at once.

## Components and control flow

```lua
local Todo = m.component(function(props)
  local done = m.signal(false) -- state of its own, per instance
  return m.button({
    function() return (done() and "[x] " or "[ ] ") .. props.title() end,
    on_press = function() done(not done()) end,
  })
end)

view:render(m.block({
  m.each(items, function(title) return Todo({ title = title }) end),
  m.show(function() return #items() == 0 end, m.inline("nothing to do", "Comment")),
}))
```

- `m.show(when, content, fallback?)` renders `content` while `when()` is truthy.
- `m.each(list, render, { key = fn }?)` renders a keyed list and keeps the UI
  of items that stay. The render callback receives item and one-based index
  accessors. Read them in dynamic children or props to follow updates.
- `m.motion.collapse(when, content, { duration? }?)` is like `show`, but the
  height animates (`duration` in ms). A preset of `transition` (see Animation).
- `m.motion.slide(key, render, { duration?, forward? }?)` slides between pages
  as `key()` changes (`forward` is `fun(from, to): boolean`). Also a preset.
- `m.use_view()` gives the view of the current component, and
  `m.use_key(lhs, fn, opts?)` binds a key while the component is mounted.
- `m.provide` / `m.inject` pass values down without props.
- `Mochi.list(items)` wraps a plain table with list methods:
  `Mochi.list(names):map(function(name) return m.block(name) end)` builds
  children once. For a list that changes, use `m.each`, which keeps the rows
  that stay.

## Windows

```lua
local win = Mochi.window({
  width = 0.5, height = 0.4, -- a fraction of the editor, or cells
  border = "rounded",
  enter = true,
  dim = true, -- dim everything under the popup; or a number from 0 to 1
})
win:close()
```

`position` (such as `"current"`, `"bottom"`, `"right"`) and `relative` make
splits and windows relative to others. `Mochi.window` also takes Neovim float
options (`title`, `title_pos`, `footer`, `footer_pos`), `keys`, `wo` (for
example `wo.winhighlight` mapping `FloatBorder` and `FloatTitle` to your
theme's `Border` and `Title` groups so bordered modals match your palette
instead of inheriting Neovim's default `FloatBorder`), and
`win:on(event, cb, opts)` (`{ buf = true }` scopes to the window's buffer;
`{ win = true }` scopes `WinClosed` to catch `:q`/`:close`; omitting `opts`
registers a global autocmd). Update options dynamically via `win.opts.*` +
`win:update()`.

For multi-window layouts, call `Mochi.layout({ wins = { ... }, layout = { ... } })`
and then `layout:show()` (and destroy every view before `layout:close()`).
`mochi.overflow` has no `"scroll"` value: to scroll a long log or list
natively with `j`/`k`/`G`/`gg`, render it in its own `Mochi.window`. See
`reference/window.md` and `reference/layout.md`.

## Animation, loaders, canvas, images, picker

Any element animates its props as CSS transitions do:

```lua
m.show(open, function()
  return m.block({
    height = "auto",
    overflow_y = "clip",
    transition = { height = 150 },  -- ms; or { duration, easing, delay }
    starting = { height = 0 },      -- as CSS @starting-style: where it enters from
    leaving = { height = 0 },       -- where it goes before show/each unmounts it
    content,
  })
end)
```

- `transition` is ms for every prop, or a table by prop, by family (`margin`,
  `padding`, `inset`, `gap`) or `all`. Props in whole cells move: sizes,
  `top`/`right`/`bottom`/`left`, margins, paddings, gaps. `height = "auto"` and
  `width = "fit"` move to the content's size. Other props change at once.
- Changing a prop (a signal) moves it from where it is now, even midway.
- `starting` and `leaving` only act under `m.show` and `m.each`, and
  `starting` not on their first run. Coming back while leaving turns around.
  Either may be `fun(box)`: `starting` gets the space it enters
  (`{ width, height }`), `leaving` its own box, as in
  `leaving = function(box) return { position = "absolute", left = -box.width } end`.
- `on_transition_end = function(prop) ... end` runs when a prop arrives.
- `m.animated(value, opts)` is a number that animates towards each value
  written to it. `m.frames(list, opts)` cycles through values. Create both
  inside `m.component` so they dispose automatically on `view:destroy()`.
- `m.loader(props)` is a spinner (`name`: `"dots"`, `"bounce"`, `"pulse"`,
  `"orbit"`, `"ripple"`, `"shade"`, `"snake"`, `"hourglass"`, `"moon"`,
  `"moon_alt"`, `"bloom"`, `"fill"`, `"flip"`, `"grow"`, `"poppy"`,
  `"quadrant"`, `"sand"`, `"sprout"`, `"twinkle"`), `m.progress(props)` is a
  bar.
- `m.canvas({ width, height, display = "block", draw = function(ctx) ... end })`
  draws directly onto a 2D cell grid (`ctx.width`, `ctx.height`, `ctx:clear`,
  `ctx:set`, `ctx:text`, `ctx:fill`, `ctx:line`, `ctx:rect`). **`display`
  defaults to `"inline"`**: pass `display = "block"` for a block surface. See
  `reference/elements.md` (`mochi.canvas.props` / `mochi.canvas.context`).
- `m.image({ data = png_bytes, width = 20, height?, alt? })` draws an image
  over its box; `alt` (string, function or element) renders when terminal image
  support is unavailable.
- `Mochi.picker({ title, items = { { label, value } }, dim?, on_select })` is a
  fuzzy picker (`dim = true` or `0..1` dims windows under a float picker).
- `Mochi.animate.set_fps(n)` changes the frame rate (60 by default).

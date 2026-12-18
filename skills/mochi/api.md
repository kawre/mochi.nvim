# The API in prose

How each part of mochi.nvim is used, with short examples, and the pitfalls
of each. `SKILL.md` lists what exists and how an element is written; this file
says how each part works. Every class, field and signature is in `reference/`.

Contents: Elements · Styles and layout · Reactivity · Components and control
flow · Keys and selection · Windows · Animation, loaders, canvas, images, picker

## Elements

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

`m.code({ lang = ... })` needs a tree-sitter parser for `lang`: without one
on the runtimepath, it falls back silently to plain text in `MochiCode`.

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
- Some props are read once, when the element mounts, and take no function:
  `display`, `click`, `overlay`, `position = "fixed"`, `transition`,
  `starting` and `leaving`.

### Text input

`m.input` is a box like any other, with the props of `m.block`, that turns
into an editor when it is pressed (`<CR>` or a click). The user types with
Vim's own keys: Insert mode, motions, registers, counts. While it has
the focus, keys of the view's components (`m.use_key`) are Vim's: a `d` of
the view does not take the `d` of `dw`.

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
  `<C-c>`. `on_submit` does not blur the input on its own — call
  `handle.blur()` inside it when `<CR>` should return to normal navigation.
  `esc = "blur"` makes one `<Esc>` leave the input; by default it goes to
  Normal mode inside it first.
- `placeholder`, `mask = true` for a password, `max_length`, `disabled`, and
  `white_space = "pre-wrap"` for several lines (`<C-CR>` submits there).
- `focus_style`, `focus_border_style`, `placeholder_style`, `disabled_style`
  and `cursor_style` style its states.
- `auto_focus = true` focuses it when it mounts. `ref = function(handle) end`
  gives a handle with `focus()`, `blur()`, `value()` and `set_cursor()`.

Every prop is in `reference/elements.md` under `mochi.input.props`.

## Styles and layout

- `style` is a highlight group name or a table such as `{ fg = "#ff0000" }`;
  which groups to use is in *Colors* in `design.md`.
- A child's style adds to its parent's: a child that sets only `fg` keeps the
  parent's `bg`; one that sets `bg` replaces it under its text.
- Reserve the size of what appears later with `m.show(when, content,
  placeholder)`, so the layout does not jump.
- **Vertical margins collapse, as in CSS.** A first child's `margin_top`
  passes through a parent with no top padding or border, so in a root with
  `height = view:rows()` it pushes the whole root down: the buffer gets one
  line more than the window and the bottom row is cut off. Space the top with
  the root's `padding_top`, not a child's `margin_top`.
- **`position = "absolute"` is placed against the nearest `position = "relative"`
  ancestor**, or the root when there is none, so give the card it belongs to
  `position = "relative"`. Its origin is that box's border box: inside a
  bordered parent, `top = 0` or `bottom = 0` sits on the border row (use `1`
  for inside the border). An `absolute` box clears what is under it (its
  parent's background too), so give it its own `style` on a colored surface;
  inside a shrink-to-fit `absolute` box (such as a toast), cap text with
  `max_width`, as `grow = 1, basis = 0` collapses its width to 0.
  `overlay = true` is for `position = "fixed"`; `position = "absolute"` + `z`
  layers inside the buffer.

### Text that fits

- **`text_overflow` needs the text cut off.** As in CSS, it marks single-line
  text where its width is cut off: give `white_space = "nowrap"` and
  `overflow_x = "hidden"`, or `"clip"` for a box whose width is fixed.
  `hidden` on either axis cuts off both and lets a flex item shrink.
- **`nowrap` text pushes the rest of its row out.** Give its box
  `overflow_x = "hidden"` and `text_overflow`, with `grow = 1, basis = 0`, so
  it takes what the row leaves. In a nested layout (a card in a two-column
  flex row, a `"1fr"` grid column), give the card or column
  `min_width = 0` (or `overflow_x = "hidden"`) too: without it, a long line
  widens its column and the columns come out unequal.
- **Text at both ends of a row** (a title on the left, a clock on the right):
  `m.flex({ justify = "between", m.block({ title, white_space = "nowrap", overflow_x = "hidden", text_overflow = "…", grow = 1, basis = 0 }), m.block({ clock, white_space = "nowrap" }) })`.
  Without `nowrap`, two blocks side by side wrap each other's text. To push a
  single line to the right, put it in `m.flex({ justify = "end", ... })`.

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
call `require("mochi.reactive").flush()` to apply them at once. `scope` and
`dispose` are on `require("mochi.reactive")`, not on `m`.

Timer callbacks run where most of the Neovim API is not allowed: wrap them in
`vim.schedule_wrap` before writing a signal.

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
  accessors. A row keeps what it was made with: read `item()` inside a
  function child or prop, or the row shows its first value after the item
  changes.
- `m.motion.collapse(when, content, { duration? }?)` is like `show`, but the
  height animates (`duration` in ms). A preset of `transition` (see Animation).
- `m.motion.slide(key, render, { duration?, forward? }?)` slides between pages
  as `key()` changes (`forward` is `fun(from, to): boolean`). Also a preset.
- `m.use_view()` gives the view of the current component, and
  `m.use_key(lhs, fn, { desc = "..." })` binds a key while the component is
  mounted (overlapping components such as pages in `m.motion.slide` stack
  cleanly — the latest one wins and the previous binding is restored on
  unmount).
- `m.provide` / `m.inject` pass values down without props.
- `Mochi.list(items)` wraps a plain table with list methods:
  `Mochi.list(names):map(function(name) return m.block(name) end)` builds
  children once. For a list that changes, use `m.each`, which keeps the rows
  that stay.

## Keys and selection

Three ways to bind keys; pick by what the key does:

| What you need | Use |
| --- | --- |
| Rows or buttons the user moves between and presses: a menu, a list that opens things, choices in a popup | `Mochi.view(win, { snap = true })` and an `m.button` per row. `j`/`k`, the mouse and `<CR>` come with it; `on_hover` styles the row under the cursor, `on_press` runs it. |
| The selection drives something else on the screen (a details panel), or the selection must persist while the cursor is elsewhere | `snap` as above, with `on_hover` writing the selection to a signal the rest reads (recipe *A list with a details panel*); or, with no cursor at all, the signal moved by `m.use_key("j", ...)` (recipe *List moved with keys*) |
| A key of a component: it works while the component is mounted | `m.use_key(lhs, fn, { desc = "..." })` inside `m.component` |
| A key of the window: it lives as long as the window (`q`, an action's letter) | `win:map("n", lhs, fn, { desc = "..." })` |

Give every key a `desc`, a few words on what it does (`"next item"`,
`"close"`): `?` in a mochi window lists the keys by it, and a key without
one shows there with nothing beside it.

- **`snap = true` moves by columns.** `j`/`k` keep to the card the cursor is
  in, and `h`/`l` cross to the nearest button in the card beside it, so cards
  side by side need no keys of your own. After every frame a cursor on no
  button moves onto the nearest one in sight, hovered: on open, and when
  buttons come in later (loaded rows, an entrance). Do not move it there
  yourself.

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
`win:update()`. A view's window is drawn in `NormalFloat`, through
`MochiNormal`, even when it is a split.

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
  bar sized as HTML `<progress>`: 10 cells by default, `width = "full"` to
  fill its cell, `grow = 1, basis = 0` for the rest of a flex row. With no
  `value` it slides back and forth.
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

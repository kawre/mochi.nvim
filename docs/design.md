# Designing TUIs with mochi.nvim

How to make a UI that is quick to use and a pleasure to look at. The recipes
show how to build each piece; this guide is about how it should look and feel.
Read it before you design a screen, and check the list at the end before you
call it done.

A UI looks pale when it uses one text color on the editor's background, puts
a border around everything, and never moves. It comes alive with backgrounds
in several shades, one accent color, a clear order of what matters, symbols
that carry meaning, and motion that shows what changed.

There is no code to copy here, on purpose: the code in the recipes and the
reference is for reference only, not a design. Design each screen for what
the user asked for, from the ideas below.

## 0. Agree on a style first

A UI can be good in more than one way, and which way is the user's taste, not
yours. Before the first screen, offer these styles, one line each, and let the
user choose. Recommend the one that fits what they asked for, first.

| Style | What it looks like | Fits |
| --- | --- | --- |
| **Calm** | Shades instead of lines: cards on a surface, muted text, one accent, light motion. The rest of this guide describes it. | dashboards and tools used all day |
| **Framed** | Panels in rounded borders with their titles on the border, like lazygit or btop. One background, compact, structure from lines. | many panes that show a lot at once |
| **Native** | Looks like Neovim itself: the colorscheme's own groups, no filled backgrounds, so it suits a transparent terminal; almost no motion. | small popups, menus, anything that should feel built in |
| **Bold** | A showpiece: a large header (an ASCII-art title or big numbers), filled blocks and badges, entrances and numbers that count up. | a start screen or a board people look at more than they work in |
| **Vivid** | Playful and colorful: several hues from the colorscheme, each with a job, filled color badges and chips, colored icons and bars on dark cards. | start screens, showcases, anything meant to be fun to look at |

Ask once, together with any other question you have before building. Skip the question when the user already
described the look, named a style, or said not to ask; without someone to ask,
pick the one that fits and say which you picked when you hand the UI over.
Keep the choice where you keep what the user prefers, if you keep anything
between sessions, and do not ask again.

Every style keeps sections 2 to 8: an order of importance, symbols with
meaning, keys where they are used, and one accent except in Vivid. What
changes:

- **Framed:** borders around panels are the structure, in `MochiBorder`, with
  the title on the border. In a multi-window `Mochi.layout`, give each
  `Mochi.window` `title = " Logs "`; inside a single view, bordered `m.block`s
  have no `title` prop — give the card `position = "relative"` and place the
  title on its top border row with `position = "absolute", top = 0, left = 2`
  (or put it on the first inner row). Use two backgrounds, the window and the
  raised selection, and less space: no blank row between panels, the focused
  panel's border in `MochiAccent`.
- **Native:** leave section 1's palette out. Text in `Normal`, `Comment`,
  `Title`, `Special` and `Directory`, the selection in `CursorLine` or
  `Visual`, borders in `FloatBorder` and titles in `FloatTitle`, no `bg` of
  your own. Motion only where something waits (a spinner), nothing on open.
- **Bold:** fill more: a header block on `MochiSurface` or in the accent,
  badges for every state, numbers large and counting up on open, rows coming
  in one after another. Still one accent, and still nothing that moves
  without a reason after the entrance.
- **Vivid:** use five or six hues instead of one accent, taken from the
  colorscheme's syntax colors so they match the user's theme:
  `Mochi.util.color("String")`, `"Constant"`, `"Type"`, `"Function"`,
  `"Keyword"`, `"Special"`. Make groups of them with
  `Mochi.util.theme`: a text group per hue, and a badge per hue, the window's
  background on the hue (`{ fg = p.base, bg = hue, bold = true }`). Give each
  hue one job and keep it: one per section, per kind of item or per state, so
  the color still says what something is; never a color picked for one row
  only. Color the icons, the key chips, the badges and the progress bars; keep
  running text in `MochiText` and metadata in `MochiMuted`, on Calm's cards
  and shades. Motion as in Bold.

## 1. Start from a palette, not from single groups

Groups such as `Title` and `Comment` only color text, so a UI built from them
is text on a flat background. Use a small palette instead: shades between
the background and the text of the colorscheme, one accent, and a color for
each state, mixed from the colorscheme so the UI follows it.

| Role | What it is for | Made from |
| --- | --- | --- |
| base | the window | `Normal` background |
| surface | cards, panels, tiles | base, 6% towards the text |
| raised | the selected row, a hovered button, empty bar | base, 12% towards the text |
| border | borders and separators | base, 22% towards the text |
| faint | what is there but not active | base, 35% towards the text |
| muted | labels, metadata, units | base, 60% towards the text |
| text | content | `Normal` foreground |
| accent | titles, the selection, the focused card | `Function` |
| ok / warn / err / info | states | `DiagnosticOk`, `DiagnosticWarn`, `DiagnosticError`, `DiagnosticInfo` |

Color lives in backgrounds as much as in text: a key is a chip with the
accent behind it, a state is a badge, the selected row is a stripe of the
raised shade with a bar of accent at its edge. A UI with three or four
backgrounds reads as depth; one with a single background reads as a log.

mochi mixes this palette for you, as groups named `Mochi` and the role:
`MochiTitle`, `MochiAccent`, `MochiText`, `MochiStrong`, `MochiMuted`,
`MochiFaint`, `MochiBorder`, `MochiSurface`, `MochiSelected`,
`MochiSelectedBar`, `MochiTrack`, `MochiKey`, `MochiKeyLabel`, and `MochiOk`,
`MochiWarn`, `MochiErr`, `MochiInfo` with a badge of each (`MochiOkBadge`,
`MochiWarnBadge`, `MochiErrBadge`, `MochiInfoBadge`). They follow the
colorscheme, and every UI can use them without setting anything up. Do not
mix colors by hand.

An app that wants an accent of its own, or groups the roles do not cover,
calls `Mochi.util.theme(name, groups?, { accent? })`: the same roles as
`Mochi<name>.<role>` (`MochiGit.Title`, `MochiGit.Key`, ...), with its accent,
plus the groups its function returns, from the same colors. They are under
mochi's prefix and apart from each other, so they never change a group of
another plugin, of mochi or of another app. `Mochi.util.palette()` gives the colors alone.

Use one accent. Two colors that both shout cancel each other out; the state
colors are for states only, never for decoration.

## 2. An order of importance, in three levels

Every row has at most three levels, and the eye should find them at once:

1. **What it is**: the title or the value, in `MochiStrong` or `MochiTitle`. One
   per card, one per row.
2. **What it says**: content, in `MochiText`.
3. **What it is about**: labels, units, times, counts, paths, in `MochiMuted`.
   Most of the text on a good screen is muted.

Numbers that matter stand out by weight and color, since a cell grid has no
larger text: a stat tile shows
`1,284` in `MochiStrong` with `commits` muted beside it, not `Commits: 1284` in
one color. Keep the unit and the number apart, and right-align columns of
numbers so they line up.

**Big text reads best as ASCII art.** When a title or a number should be
larger than a cell, a figlet-style font of line characters (`_`, `|`, `/`,
`\`) tends to work better than letters built from filled cells (`█`, `▀`,
`▄`, or boxes with a background): at the sizes a terminal allows, filled
letters blur into smudges, depend on the font drawing block characters
seamlessly, and cost a box per cell, while line letters stay legible in any
font and theme. For example, one `m.block` per line:

```text
                         _      _
 _ __ ___    ___    ___ | |__  (_)
| '_ ` _ \  / _ \  / __|| '_ \ | |
| | | | | || (_) || (__ | | | || |
|_| |_| |_| \___/  \___||_| |_||_|
```

`figlet` is often not installed, so writing the letters into the code is
safer than calling it at runtime. A big word takes a lot of width; a plain
fallback for narrow windows keeps it from breaking the layout. Other ways to
make text big, or no big text at all, are fine where the design calls for
them.

## 3. Layout: space, cards, alignment

- **Center what is small, fill only what is big.** A screen of a few cards
  (a dashboard, a start screen, a menu, a form) is a column of its own width,
  centered in the window both ways, as every start screen does: a flex with
  `direction = "column"`, `justify = "center"`, `align = "center"` and the
  window's height, around a block with a width capped at what the content needs
  (`math.min(100, view:columns() - 4)`). Stretching three cards across 200
  columns leaves them far apart and the eye travelling. Fill the window only
  when the content is that big: a long list, a log, a diff, a file tree, or
  more cards than fit in the centered width.
- **Pad a box evenly.** A filled box (a tile, a chip, a card) gets the same
  space on opposite sides: `padding = { 0, 1 }`, or `{ 1, 2 }` when it should
  breathe. Never an empty row or a `" "` element on one side to make room: it
  reads as a mistake, not as space.
- **Space before borders.** A blank row between sections, `padding = { 0, 1 }`
  inside boxes and `gap = 2` between columns separate things better than lines
  do. Borders are for cards, and a card's border is in `MochiBorder`, a shade
  close to the background, never in the text color.
- **Cards** have a header row: an icon and the title on the left, a count or a
  badge on the right (text at both ends of a row, in `api.md`), then content.
- **Columns** use the grid: `m.grid({ columns = { "1fr", "1fr", "1fr" }, gap =
  { 0, 2 } })` shares the width of the column the cards sit in.
- **Rows** in a list have the same shape: a fixed-width column for the state,
  the name taking the rest (`grow = 1, basis = 0`, `white_space = "nowrap"`,
  `overflow_x = "hidden"`, `text_overflow = "…"`), and a right-aligned column
  for the number. Truncate long text; never let it wrap a row in two.
- **A header** names the app and the context (the project, the branch, the
  time). It sits at the top of the centered column, not stretched across the
  window.

## 4. Symbols that carry meaning

Text is the slowest way to say a state. Use a symbol, and color it:

| Meaning | Symbols |
| --- | --- |
| state | `●` `○` `◐` `✓` `✗` `!` |
| selection, focus | `▎` at the edge of the row, `›` `▸` `▾` |
| trend | `↑` `↓` `→`, a sparkline `▁▂▃▄▅▆▇█` |
| amount | `m.progress`, or `▰▱`, `■ ` cells for a heatmap |
| busy | `m.loader({ name = "dots" })`, never a static "Loading..." |
| separator | `·` between items, `│` between columns, `─` under a header |

Nerd Font icons give each card and each kind of item its own face, and most
users of Neovim UIs have them. Write them by code point, which survives being
copied: `vim.fn.nr2char(0xf233)` is a server, `0xf071` a warning, `0xf0e7` a
bolt, `0xf126` a branch. Keep an icon to one cell, a
space after it, and the same icon for the same thing everywhere.

## 5. State you can see

- **Selection**: the row gets the raised background across its full width and
  a `▎` in the accent at its left edge. Inverting the colors (`Visual`) is
  loud and hides the colors of the row.
- **Focus**: the focused card's border turns to the accent
  (`border_style = function() ... end`), the others stay quiet.
- **Hover** on a button raises it, as selection does.
- **Disabled or done**: `MochiFaint`, or strikethrough for a finished task.
- **Empty**: a centered icon, one muted line that says what goes here, and the
  key that adds the first one. An empty card is never blank.
- **Errors** say what happened and what to do, with the state badge, inside
  the UI: a toast, not `vim.notify` alone.

## 6. Keys the user does not have to guess

Hints, each with why it helps. They are about what the user can find, not
about how it looks: how each one shows is a design choice that fits the
style of section 0 and the UI you are building. The examples are one way of
many.

1. **The user knows what to press.** Every key that does something can
   be found from the screen: on the thing it acts on, in a hint, or in the
   `?` list. A key only the code knows about is a key nobody uses.
2. **`h`/`j`/`k`/`l` keep their meaning.** They and Neovim's other motions
   (`w`, `b`, `gg`, `G`, `<C-d>`, ...) move, as in every buffer: the cursor,
   or, in a view that hides it, the selection, in the same direction. Their
   meaning is in the user's fingers, so giving them another job (turning a
   page, switching a tab, deleting) surprises them; other keys fit those
   better.
3. **`?` answers in every window.** `Mochi.window` maps `?`, as it maps `q`, to
   a list of the window's keys built from the `desc` of each mapping, so give
   every key a `desc` (`win:map(..., { desc = "refresh" })`,
   `m.use_key(..., { desc = ... })`), including a `q` you map yourself. A box
   drawn over the content that acts as a window of its own (a dialog, a menu
   with `position = "absolute"` or `"fixed"`) is a window too. Its own `?`
   can call `win:help({ title = ..., keys = ... })` to list its own keys
   rather than the screen's (recipe *A dialog drawn over the content*).
4. **What can close shows how.** A window or dialog that closes is easier to
   leave when the way out is in sight, not only behind `?`. `q` closes what it is in, as in every
   plugin, so users reach for it first; something that quits Neovim itself
   is safer on another key.
5. **What matters stands out from what helps.** Two kinds of keys are on a
   screen. *Hints* help the user get around: moving, tabs, `?`. They are
   quiet and can be left out where every Neovim user knows them. *Actions
   that matter*, such as closing, confirming, cancelling, and above all
   anything that destroys something, are part of the interface. They deserve
   a clear place of their own, with their key on them: in a faint line of
   hints the eye passes over them.

Some ways to get there, to take or leave:

- Actions that start something (new file, find, refresh) can be rows or
  buttons in the content, with their key on them, found where the user
  looks.
- What an item does can belong on the item: the selected row says it opens.
  A row that does nothing is not selectable, so the user does not wonder
  which rows open.
- Places you go to (a tab, a pane) can carry their key on their own label,
  and a key that works only in a focused pane can show in that pane.
- A key that toggles can say what it does now (`f back` while a panel fills
  the screen).
- If keys show as chips, leave a space between a chip and its label, and
  keep chips on neighbouring rows from touching, or they run into a bar of
  color.

## 7. Motion that says what changed

Motion is how a terminal UI feels alive, and each movement should explain
something:

- **Entrances**: rows and cards arrive one after another, 40 to 80 ms apart,
  with `m.show` keeping their place so nothing jumps.
- **Numbers count up** to their value with `m.animated`, and bars fill.
- **Panels open and close** with `transition` and `m.motion.collapse`; pages
  slide with `m.motion.slide`; new rows grow in with `starting`, removed ones
  shrink out with `leaving`.
- **Live data moves**: a sparkline shifts, a clock ticks, a spinner turns while
  something works.

Keep movements short, 120 to 300 ms, eased out (`"out_cubic"`). Something
that moves all the time draws the eye away from the content: let ambient
motion be small (a spinner, a shine across a logo drawn on `m.canvas`), and
stop timers in `m.on_cleanup`.

## 8. Functional first

Beauty is what makes a fast UI pleasant, not a replacement for one:

- The first screen answers the question the UI exists for, without a key
  press: the failing check, the number that changed, the next meeting.
- Every action has a key the user can find, and a `desc` for `?`
  (section 6); `j`/`k` move and nothing else, `q` closes.
- Feedback comes at once: a pressed key changes something in the same frame,
  or a spinner says it is on its way.
- It works at 80 columns and 24 rows, and in a large window it stays a
  centered column of readable width, unless its content needs the room. Check both with the script in *Check a UI
  without looking at it* (`vim.o.columns, vim.o.lines = 80, 24`, then 160, 45).

## 9. Look at it, and ask

A frame of text tells you what is on the screen, not how it looks: whether the
shades are far enough apart, whether the accent is the only thing that
shouts, whether a card reads as a card. Look at a picture of it.
`Mochi.devkit.screenshot` runs a script that opens the UI in a child Neovim,
attached the way a terminal is, and writes what its screen shows, with every
window, border and color, as a page, and as a PNG when Chromium or Firefox is
installed:

```sh
nvim --headless -c 'lua require("mochi"); local r = Mochi.devkit.screenshot({ script = "/tmp/open_ui.lua", out = "/tmp/ui.html", png = true, keys = "jj", wait = 500 }); print(r.png or r.html, vim.inspect(r.errors))' -c 'qa!'
```

`script` opens the UI as the user would (`require("ui.dash").open()`). The
child loads the user's config; in a plugin repository without one, pass
`args = { "-u", "NONE", "--cmd", "set rtp+=." }`, and start the outer `nvim`
with the same `-u NONE --cmd 'set rtp+=.'` so it finds mochi too. `keys` are typed after it,
and `wait` gives timers and animations time to run. Use the headless text check
script while iterating on layout and behavior, and reserve PNG screenshots for
the final visual pass: capture 1–3 key views (main screen, `80x24`, and one
modal if present — not every tab or intermediate tweak), open the PNGs to judge
against the checklist at the end, and re-shoot only a view you change. Icons
need a Nerd Font installed for the browser to draw them; a box in their place
is the font, not the UI.

Then show it to the user, at most at two moments: when the first screen
stands, and after a change to how the whole UI looks. Not after every tweak.
Send the picture, say in a sentence what you aimed for, and ask whether it is
going the right way, with a way to stop the questions:

> Here is the first screen: a card per service, the selection in the accent.
> Is this the direction you want? (Say "don't ask" and I will carry on without
> checking in.)

Skip the question when the user already said not to ask, to just build it, or
to work without stopping, here or in their agent instructions (`AGENTS.md`,
`CLAUDE.md`). Once they opt out, do not ask again, and keep the opt-out where
you keep what the user prefers, if you keep anything between sessions. Without
someone to ask, as in a run of its own, look at the picture and carry on.

## Before you call it done

The list is for Calm; where the style chosen in section 0 says otherwise, the
style wins.

Render it headlessly with the check script and read the frame and its
highlights, then take a screenshot and look at it:

- [ ] There are at least three background shades: the window, cards or tiles,
      and the selection.
- [ ] There is one accent, and the state colors appear only on states.
- [ ] Most text is muted; titles and values stand out by weight and color.
- [ ] Borders are in a shade near the background, and space separates more
      than lines do.
- [ ] States are symbols with color; anything that waits has a spinner.
- [ ] Something moves when the UI opens, and when the data changes.
- [ ] Actions are rows or buttons in the content with their key on them; no
      bar of chips.
- [ ] Every key the UI maps can be found from the screen or `?`, and has a
      `desc`: press `?` in each window and compare the list with the code.
- [ ] `h`/`j`/`k`/`l` and the other motions only move.
- [ ] Every window and dialog that closes shows how; `q` closes, and timers
      stop on close.
- [ ] Closing, confirming and destructive actions stand out from the hints.
- [ ] A row that opens shows it when selected; a row that does not cannot be
      selected.
- [ ] Every filled box has even padding, with no blank row on one side.
- [ ] What should line up across rows does: in the dump, bars, numbers and
      labels start and end in the same columns on every row. Such rows are
      one `m.grid` with shared columns, not flex rows sized by counting.
- [ ] Nothing overflows or wraps at 80×24; a screen of a few cards is centered
      in a large window, not stretched.

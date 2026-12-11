# Designing TUIs with mochi.nvim

What mochi gives you for the look of a UI, and a few hints with their reasons.
They are starting points, not rules: design each screen for what the user
asked for. There is no code here on purpose; the code in the recipes is
for reference only, not a design.

## Agree on a style first

Taste is the user's. Before the first screen, offer these in one line each,
recommend the one that fits, and ask once along with any other question.
Skip it when they already described the look or said not to ask; with no one
to ask, pick one and say which.

| Style | Looks like | Fits |
| --- | --- | --- |
| **Calm** | cards in shades on a surface, muted text, one accent, light motion | tools used all day |
| **Framed** | rounded borders with titles on them, one background, compact, like lazygit | many panes at once |
| **Native** | the colorscheme's own groups, no filled backgrounds, almost no motion | small popups and menus that should feel built in |
| **Bold** | a big ASCII-art header, filled badges, entrances, numbers that count up | start screens, boards |
| **Vivid** | several hues from the colorscheme's syntax colors, each with one job | showcases, anything meant to be fun |

## Colors

mochi mixes a palette from the colorscheme, so a UI follows the user's theme,
light ones included, with nothing to set up. Use these groups rather than
mixing colors by hand:

- Shades from the background up: `MochiSurface` (cards), `MochiSelected` with
  `MochiSelectedBar` (the selected row), `MochiTrack`, `MochiBorder`.
- Text by importance: `MochiTitle`, `MochiStrong`, `MochiText`, `MochiMuted`,
  `MochiFaint`; `MochiAccent` for the one accent.
- States: `MochiOk`, `MochiWarn`, `MochiErr`, `MochiInfo`, each with a badge
  (`MochiOkBadge`, ...). Keys: `MochiKey` (a chip), `MochiKeyLabel`.

An app that wants its own accent or extra groups calls
`Mochi.util.theme(name, groups?, { accent? })`, which gives the same roles
under `Mochi<name>.` without touching anyone else's groups.
`Mochi.util.color("String")` reads a colorscheme color, for Vivid's hues.
Native leaves all this out and uses `Normal`, `Comment`, `CursorLine` and
`FloatBorder`.

## Hints

- **Depth comes from backgrounds.** Several shades read as structure; one
  text color on one background reads as a log. A single accent keeps it clear
  what matters, and state colors are clearest when they mean only states.
- **Most text can be muted**, so titles and values stand out by weight and
  color. A terminal has no larger font.
- **Big text reads best as ASCII art** (figlet-style line characters). Letters
  of filled cells smudge at terminal sizes. Write the letters into the code,
  since `figlet` is often not installed.
- **Small screens can be centered**, not stretched: a few cards spread over
  200 columns leave the eye travelling. Fill the window when the content is
  that big.
- **Columns that line up are one `m.grid`**, not flex rows sized by counting.
- **Symbols say state faster than words** (`●` `✓` `✗` `›`), and
  `m.loader` beats a static "Loading...". Nerd Font icons are fine, one cell
  wide, through `Mochi.util.icon(0xf126, "*")`, which falls back for users
  without a Nerd Font.
- **Rows in a list read fastest when they share one shape**: a narrow column
  for a state symbol when the items have a state (running, current, done;
  a saved request has none, so a dot there is only noise), the name, then
  what is known about the item as small symbols after it (ahead/behind,
  dirty). The selected row raises with
  `MochiSelectedBar`, so where the cursor is and which item is current never
  look alike.
- **The pane that takes the keys shows it**: its border in the accent
  (`border_style` takes a function), the others in `MochiBorder`. With two
  or more panes, the user then sees at a glance where `j`/`k` go.
- **Key hints can sit on the window's own border** (the `footer` option),
  where they take no row and keep a small window compact. A confirm or other
  action popup can put its actions there too (`y Delete  n Cancel`). Border
  text is highlighted chunks the cursor cannot reach, so each such action
  needs its own key. Start and end it with the same plain space, so a key
  drawn as a chip touches the border on neither side.
- **Keys the user never has to guess.** Every key can be found on the screen
  near what it acts on. `h`/`j`/`k`/`l` stay movement, since users press them
  without thinking. How to close is always visible, with `q` closing as users
  expect. Close, confirm and destructive actions stand apart from navigation
  hints. Every key needs a `desc` (`win:map` and `m.use_key` take one),
  since `?` in any mochi window lists the keys by it; a screen with more keys
  than fit can show the main ones and say that `?` has the rest.
- **Motion should say what changed**: entrances, a panel opening, a number
  counting up, short and eased out. Motion that never stops pulls the eye from
  the content. Timers stop in `m.on_cleanup`.
- **It works at 80x24**, and a blank window reads as broken, so loading,
  empty and failed states deserve a look.

## Look at it, and ask

A text dump shows what is on screen, not how it looks. `Mochi.devkit.screenshot`
opens the UI in a child Neovim and writes its screen, colors and all, as a page,
and as a PNG when Chromium or Firefox is installed:

```sh
nvim --headless -c 'lua require("mochi"); local r = Mochi.devkit.screenshot({ script = "/tmp/open_ui.lua", out = "/tmp/ui.html", png = true, keys = "jj", wait = 500 }); print(r.png or r.html, vim.inspect(r.errors))' -c 'qa!'
```

`script` opens the UI as the user would. In a plugin repository without a
config, pass `args = { "-u", "NONE", "--cmd", "set rtp+=." }` and start the
outer `nvim` the same way. Iterate with the text check, and take a few
screenshots for the final pass. A box instead of an icon means the browser
lacks a Nerd Font, not that the UI is wrong.

Show the user a picture when the first screen stands and after a change to
the whole look, not after every tweak, and ask whether it is going the right
way. Skip asking when they said not to, and keep that preference if you keep
any between sessions.

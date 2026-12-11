# Colors from the colorscheme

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

local win = Mochi.window({ width = 30, height = 3, border = "rounded", enter = true })
Mochi.view(win):render(m.block({
  m.inline("Build ", "MochiBuild.Accent"),
  m.inline(" passing ", "MochiBuild.Badge"),
}))
```

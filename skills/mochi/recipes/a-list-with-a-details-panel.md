# A list with a details panel

The list on the left, what the selected row holds on the right: the shape of
a git log, a list of containers or of tests. The rows are buttons in a `snap`
view, so `j`, `k`, a click and `<CR>` come with it. Each row's `on_hover`
writes the selection to one signal, the rows and the panel read it, and moving
the cursor shows the next row's details. `<CR>` presses the row under the
cursor. When the details cost a command to get, load them in `on_press`
instead, as *Live data from a command* does, and show a loader meanwhile.

```lua
local m = require("mochi")

local commits = {
  { hash = "9606e64", subject = "fix(ci): keep pull_request_target for forks", when = "2 hours ago", files = { "M .github/workflows/labels.yml" } },
  { hash = "c07b4f9", subject = "fix(ci): label pull requests on pull_request", when = "3 hours ago", files = { "M .github/workflows/labels.yml" } },
  { hash = "c077430", subject = "docs: contributing guide and pull request template", when = "yesterday", files = { "A CONTRIBUTING.md", "A .github/pull_request_template.md" } },
}
local selected = m.signal(1)

local win = Mochi.window({ width = 90, height = 7, border = "rounded", title = " git log ", enter = true })
-- `snap` keeps the cursor on the rows and hovers the first one on open.
local view = Mochi.view(win, { hide_cursor = true, snap = true })

local function Row(i, c)
  local function on()
    return selected() == i
  end
  return m.button({
    width = "full",
    on_hover = function(hovered)
      if hovered then
        selected(i)
      end
    end,
    on_press = function()
      vim.notify("checkout " .. c.hash)
    end,
    style = function()
      return on() and "MochiSelected" or nil
    end,
    m.flex({
      gap = 1,
      m.inline({
        function()
          return on() and "▎" or " "
        end,
        style = function()
          return on() and "MochiSelectedBar" or nil
        end,
      }),
      m.inline(c.hash, "MochiAccent"),
      -- The subject takes the rest of the row and ends in "…" when it is long.
      m.block({
        c.subject,
        grow = 1,
        basis = 0,
        white_space = "nowrap",
        overflow_x = "hidden",
        text_overflow = "…",
      }),
      m.inline(c.when .. " ", "MochiMuted"),
    }),
  })
end

local rows = {}
for i, c in ipairs(commits) do
  rows[i] = Row(i, c)
end

-- The panel reads the selection: only it lays out again when the row changes.
local function Details()
  return function()
    local c = commits[selected()]
    local out = {
      m.block(c.subject, "MochiStrong"),
      m.block(c.hash .. " · " .. c.when, "MochiMuted"),
      m.newl(),
    }
    for _, file in ipairs(c.files) do
      out[#out + 1] = m.block({ file, white_space = "nowrap", overflow_x = "hidden", text_overflow = "…" })
    end
    return out
  end
end

view:render(m.grid({
  columns = { "3fr", "2fr" },
  gap = { 0, 2 },
  -- `overflow_x = "hidden"` keeps a long subject from widening its column.
  m.block({ overflow_x = "hidden", rows }),
  m.block({ overflow_x = "hidden", Details() }),
}))

win:on("WinClosed", function()
  view:destroy()
end, { win = true })
```

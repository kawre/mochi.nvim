# A line cursor and a range of lines

A cursor that moves line by line, `v` to start a selection, and a note shown
under the last line of it. Every row reads the signals in its `style`, so
moving the cursor restyles two rows and lays nothing out. A selection is only
an anchor and the cursor: the range is whatever is between them.

```lua
local m = require("mochi")

local lines = {
  "local function take(now)",
  "  tokens = tokens + now - last",
  "  last = now",
  "  return tokens >= 1",
  "end",
}

local cursor = m.signal(1)
local anchor = m.signal(nil) -- where the selection started, while there is one
local notes = m.signal({}) -- { to = the last line, label = "2–3", text = "..." }

local function range()
  local from = anchor() or cursor()
  return math.min(from, cursor()), math.max(from, cursor())
end

local function note_at(i)
  for _, note in ipairs(notes()) do
    if note.to == i then
      return note
    end
  end
end

local rows = {}
for i, text in ipairs(lines) do
  rows[i] = m.block({
    m.block({
      style = function()
        local lo, hi = range()
        if anchor() and i >= lo and i <= hi then
          return "Visual"
        end
        return cursor() == i and "CursorLine" or nil
      end,
      m.inline(("%2d  "):format(i), "Comment"),
      m.inline(text),
    }),
    m.show(
      function()
        return note_at(i) ~= nil
      end,
      m.block({
        margin_left = 4,
        border = "rounded",
        border_style = "Special",
        padding = { 0, 1 },
        m.inline(function()
          local note = note_at(i)
          return note and ("lines " .. note.label .. ": " .. note.text) or ""
        end, "String"),
      })
    ),
  })
end

local win = Mochi.window({ width = 60, height = 14, border = "rounded", enter = true })
Mochi.view(win, { hide_cursor = true }):render(m.block(rows))

win:map("n", "j", function()
  cursor(math.min(#lines, cursor() + 1))
end, { desc = "next line" })
win:map("n", "k", function()
  cursor(math.max(1, cursor() - 1))
end, { desc = "previous line" })
win:map("n", "v", function()
  anchor(anchor() == nil and cursor() or nil)
end, { desc = "start or end a range" })
win:map("n", "c", function()
  local lo, hi = range()
  local list = vim.deepcopy(notes())
  list[#list + 1] = { to = hi, label = lo .. "–" .. hi, text = "why not use math.min here?" }
  notes(list)
  anchor(nil)
end, { desc = "comment on the lines" })
```

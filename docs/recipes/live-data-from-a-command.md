# Live data from a command

Run a command, show what it prints, and run it again on a key. The callback of
`vim.system` runs outside the main loop, so schedule before writing signals. A
function child that returns elements is built again whenever what it reads
changes, which is what you want for output that is replaced as a whole. Kill
the job when the view goes.

```lua
local m = require("mochi")

-- Use { "git", "status", "--short" }, { "docker", "ps" } or any command.
local CMD = { "printf", "first\nsecond\nthird\n" }

local lines = m.signal({})
local loading = m.signal(true)
local job

local function refresh()
  if job then
    job:kill(15)
  end
  loading(true)
  job = vim.system(CMD, { text = true }, function(result)
    vim.schedule(function()
      lines(vim.split(vim.trim(result.stdout or ""), "\n", { plain = true }))
      loading(false)
    end)
  end)
end

local Output = m.component(function()
  refresh()
  m.on_cleanup(function()
    if job then
      job:kill(15)
    end
  end)
  return m.block({
    m.show(
      loading,
      m.block("running…", "Comment"),
      m.block(function()
        local rows = {}
        for i, line in ipairs(lines()) do
          rows[i] = m.block(line)
        end
        return rows
      end)
    ),
  })
end)

local win = Mochi.window({ width = 40, height = 6, border = "rounded", enter = true })
local view = Mochi.view(win)
view:render(m.block({ padding = { 0, 1 }, m.block("Output", "Title"), Output() }))

win:map("n", "r", refresh, { desc = "refresh" })
win:map("n", "q", function()
  view:destroy()
  win:close()
end, { desc = "close" })
```

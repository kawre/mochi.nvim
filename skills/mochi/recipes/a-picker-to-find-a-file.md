# A picker to find a file

`Mochi.picker` takes the items and calls `on_select` with the `value` of the
one chosen. For files, list them once with `vim.fs.dir`, skipping hidden
folders and build output, and stop at a limit so a large tree cannot hold up
the editor.

```lua
local SKIP = { [".git"] = true, node_modules = true, target = true }

local function files(limit)
  local out = {}
  for path, kind in vim.fs.dir(".", {
    depth = 6,
    skip = function(dir)
      return not SKIP[vim.fs.basename(dir)] and not vim.startswith(vim.fs.basename(dir), ".")
    end,
  }) do
    if kind == "file" then
      out[#out + 1] = { label = path, value = path }
      if #out >= limit then
        break
      end
    end
  end
  table.sort(out, function(a, b)
    return a.label < b.label
  end)
  return out
end

Mochi.picker({
  title = "Find file",
  items = files(2000),
  on_select = function(path)
    vim.cmd.edit(vim.fn.fnameescape(path))
  end,
})
```

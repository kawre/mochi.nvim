# Setting up before you build

The details behind *Before you build* in `SKILL.md`: how to install mochi.nvim
with each plugin manager, how to check that it loads, where the files of a UI
go, and which plugins may already do what the user asked for.

## Install mochi.nvim

With each plugin manager:

- **lazy.nvim**: `{ "kawre/mochi.nvim", version = "*" }`. lazy.nvim runs
  `build.lua` by itself, which downloads the release engine.
- **vim.pack (Neovim 0.12+)**: add a `PackChanged` autocmd that runs
  `vim.system({ "nvim", "-l", "build.lua" }, { cwd = ev.data.path }):wait()`
  when `ev.data.spec.name == "mochi.nvim"` and `ev.data.kind ~= "delete"`,
  before `vim.pack.add({ { src = "https://github.com/kawre/mochi.nvim", version = vim.version.range("*") } })`.
- **Other plugin managers**: add `kawre/mochi.nvim` and run `nvim -l build.lua`
  in the plugin's folder.

It needs Neovim 0.10 or newer. `build.lua` downloads the engine of the release,
or builds it with `cargo build --release` when there is none.

## Check that it loads

Use the directory containing Mochi's `lua/` and engine files:

```sh
nvim --headless -u NONE -i NONE --cmd 'set rtp^=/path/to/mochi.nvim' \
  -c 'lua local ok, err = pcall(function() require("mochi"); require("mochi.core") end); if not ok then print(err); vim.cmd.cquit() end' \
  -c 'qa!'
```

When the engine fails to load, check `:checkhealth mochi` for the cause.
If it needs to be built, get authorization before running `nvim -l build.lua`
in the plugin's folder or `:Lazy build mochi.nvim`.

## Where the files go

- **In the user's config**, follow a namespace it already has instead of
  `lua/ui/`, such as `lua/custom/`. Register the command or key in
  `<config>/plugin/<name>.lua`, which Neovim loads by itself, or where the
  config keeps its keys or its lazy specs, so the user can open it at once.
- **In a plugin**, follow the repository's layout, with commands where the
  plugin defines its own.
- **A one-off script**, only when the user asks for one: where they say, with
  `:luafile <path>` to run it.

## Plugins that may already do it

When integrating with the user's config, check whether these features share
a mapping, command, or startup hook with the new UI.

- A start screen or dashboard: `alpha-nvim`, `dashboard-nvim`, `mini.starter`,
  `vim-startify`, or the `dashboard` of `snacks.nvim`.
- A git UI: `neogit`, `lazygit.nvim`, `vim-fugitive`, `diffview.nvim`.
- A file explorer: `neo-tree.nvim`, `nvim-tree.lua`, `oil.nvim`, `mini.files`.
- A picker or launcher: `telescope.nvim`, `fzf-lua`, `mini.pick`, or the
  `picker` of `snacks.nvim`.

Some plugins bundle several features, such as `snacks.nvim`. Check which ones
the config enables. When there is a collision, prefer a separate command or
mapping if it fits the request. If the user needs to choose, offer:

- **Turn off only the feature that overlaps**, such as `dashboard` in the
  options of `snacks.nvim`, or `enabled = false` on the spec of a plugin they no
  longer need. The plugin stays in the config, so undoing it is one line.
- **Keep both**, with what to change so they do not collide, such as another
  key, or a command to open yours.

Afterwards, say exactly what you changed and how to undo it.

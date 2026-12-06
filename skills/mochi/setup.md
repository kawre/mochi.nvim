# Setting up before you build

The details behind *Before you build* in `SKILL.md`: how to install mochi.nvim
with each plugin manager, how to check that it loads, where the files of a UI
go, and which plugins may already do what the user asked for.

## Install mochi.nvim

Offer to add it with the plugin manager the config already uses, and wait for
the user's yes before changing their config:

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

With the user's config, so plugins load (no `-u NONE`):

```sh
nvim --headless -c 'lua local ok, err = pcall(function() require("mochi"); require("mochi.core") end); print(ok and "OK" or err)' -c q
```

When `mochi` loads but `mochi.core` does not, the engine is not there yet: tell
the user to run `nvim -l build.lua` in the plugin's folder (or
`:Lazy build mochi.nvim`), and `:checkhealth mochi` to check.

## Where the files go

Never into an unrelated project the agent happens to be working in:

- **A UI for the user's own Neovim** (a dashboard, a git or docker UI, a menu,
  a launcher), even when asked from another repository: the module in
  `<config>/lua/ui/<name>.lua`, where `<config>` is `vim.fn.stdpath("config")`,
  following a namespace the config already has, such as `lua/custom/`. Register
  a command or a key in `<config>/plugin/<name>.lua`, which Neovim loads by
  itself, or where the config keeps its keys or its lazy specs, so the user can
  open it at once.
- **A Neovim plugin** (the workspace has `lua/<plugin>/`): under
  `lua/<plugin>/ui/<name>.lua`, as the repository is laid out, with commands
  where the plugin defines its own.
- **A one-off script**, only when the user asks for one: where they say, with
  `:luafile <path>` to run it.

## Plugins that may already do it

Look in the config, without starting Neovim, for a plugin that does what the
user asked for. Some examples, not a list to match: judge by what it does.

- A start screen or dashboard: `alpha-nvim`, `dashboard-nvim`, `mini.starter`,
  `vim-startify`, or the `dashboard` of `snacks.nvim`.
- A git UI: `neogit`, `lazygit.nvim`, `vim-fugitive`, `diffview.nvim`.
- A file explorer: `neo-tree.nvim`, `nvim-tree.lua`, `oil.nvim`, `mini.files`.
- A picker or launcher: `telescope.nvim`, `fzf-lua`, `mini.pick`, or the
  `picker` of `snacks.nvim`.

Some plugins bundle several features, such as `snacks.nvim`: look at which the
config turns on, and name the feature, not only the plugin. Two things that
both open on `VimEnter`, or bind the same key, fight. Offer the user:

- **Turn off only the feature that overlaps**, such as `dashboard` in the
  options of `snacks.nvim`, or `enabled = false` on the spec of a plugin they no
  longer need. The plugin stays in the config, so undoing it is one line.
- **Keep both**, with what to change so they do not collide, such as another
  key, or a command to open yours.

Never uninstall a plugin or delete its config yourself. Afterwards, say exactly
what you changed and how to undo it.

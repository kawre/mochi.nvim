# Contributing to mochi.nvim

Thanks for helping out. Bug reports and feature requests go through the
[issue forms](https://github.com/kawre/mochi.nvim/issues/new/choose), and
questions through [Discussions](https://github.com/kawre/mochi.nvim/discussions).

## Setup

You need Neovim 0.10 or newer, a Rust toolchain, and
[StyLua](https://github.com/JohnnyMorganz/StyLua) for formatting.

```sh
git clone https://github.com/kawre/mochi.nvim
cd mochi.nvim
make build      # the native engine, with cargo build --release
```

The Lua half lives in `lua/mochi/`, the Rust layout engine in
`lua/mochi/core/`. To try a change in your own config, point your plugin
manager at the clone, for example `dir = "~/code/mochi.nvim"` with lazy.nvim.
`:Mochi playground` opens a file that renders into a preview on every save,
and `:Mochi inspect` shows the element tree, box model and frame times of a
view.

## Tests

Every change comes with tests. They use
[mini.test](https://github.com/echasnovski/mini.test), fetched into `deps/` the
first time.

```sh
make test                                # build, then every Lua test file
make test_file FILE=tests/test_view.lua  # one file
make test_engine                         # the Rust unit tests
make test BROWSER=1                      # also compare layouts with headless Chromium
make bench_check                         # fail if a stress workload does more work
```

Layout should behave the way CSS does. When you fix a layout bug, the browser
comparison in `tests/browser/` is the reference.

## Before you open a pull request

```sh
make format       # StyLua and cargo fmt
make lint         # clippy
make docs_check   # the API reference can be built from your annotations
```

The API reference is generated from the LuaLS annotations in `lua/`: describe
every public function and field there. `docs/api/`, `doc/mochi.txt`,
`llms.txt` and `skills/mochi/` are written by CI after a merge. Leave them
out, or write them with `make docs`: CI rejects a pull request whose copy of
them differs from what their sources make. The agent skill comes from
`skill-source/`, `docs/recipes/` and `docs/design.md`, which you do edit.
Its tests are in `skill-source/evals/`, outside the skill; `make skill_evals`
runs them with `claude plugin eval` (real, paid model runs).

## Pull requests

- Use a [conventional commit](https://www.conventionalcommits.org) title, such
  as `fix(picker): ...` or `feat(view): ...`. Pull requests are squash-merged,
  so the title becomes the commit on master, the changelog entry, and the
  labels. Add `!` for a breaking change.
- Keep one change per pull request.
- mochi.nvim is pre-1.0: the API can still change, but say so in the pull
  request when yours does.

--- The global `Mochi`, set when Neovim starts (plugin/mochi.lua) and by
--- `require("mochi")`. Each module loads the first time it is read:
--- `Mochi.window(opts)`, `Mochi.view(win)`.
---@class mochi.global
---@field package core mochi.core
---@field animate mochi.animate animations, the clock and easings
---@field log mochi.logger notifications for the user: `Mochi.log(...)`
---@field util mochi.util colors from the colorscheme, highlight groups, throttling
---@field devkit mochi.devkit the inspector, a check of a UI without a screen, and screenshots of it
---@field playground mochi.playground a file and a live preview of it, side by side
---@field package factory mochi.factory
---@field window mochi.window floats and splits: `Mochi.window(opts)`
---@field package config mochi.config
---@field package cmd mochi.cmd
---@field layout mochi.layout windows laid out in boxes: `Mochi.layout(opts)`
---@field package object mochi.object
---@field package singleton mochi.singleton
---@field view mochi.view what draws elements into a window: `Mochi.view(win, opts)`
---@field image mochi.image the backend that draws images, and how big they are
---@field picker mochi.picker|fun(opts: mochi.picker.opts): mochi.picker.instance call it to open a picker in windows of its own
---@field reactive mochi.reactive signals, effects, scopes and `flush`
---@field list mochi.list|fun(tbl?: table): mochi.list call it to make a list with methods
---@field views table<mochi.view, true> every view open, as keys: `Mochi.view` adds one, `view:destroy()` takes it away. Weak, so a view nothing else holds can still be collected
_G.Mochi = setmetatable({ views = setmetatable({}, { __mode = "k" }) }, {
	__index = function(t, k)
		t[k] = require("mochi." .. k)
		return rawget(t, k)
	end,
})

return _G.Mochi

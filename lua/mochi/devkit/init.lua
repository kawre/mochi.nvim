---@class mochi.devkit
local M = {}

--- The inspector. Loaded on first use, because it needs the native core.
---@package
---@return mochi.devkit.tree
function M.tree()
	return require("mochi.devkit.tree") --[[@as mochi.devkit.tree]]
end

--- Toggles the inspector for the view in the current window or tab.
function M.inspect()
	local view = Mochi.view.find()
	if view then
		M.tree().toggle(view)
	else
		Mochi.log.warn("No view to inspect")
	end
end

--- Runs a script in a child Neovim, the way a terminal shows it, and writes
--- what its screen shows as a page, and as a PNG when a browser is installed.
--- `m.image` images are on it too, over the cells they cover.
---@param opts mochi.devkit.screenshot.opts
---@return mochi.devkit.screenshot.result
function M.screenshot(opts)
	return require("mochi.devkit.screenshot")(opts)
end

--- Checks a UI without a screen, in a headless script: `dump()` prints every
--- open view as text with what is cut off and highlighted, `feed(keys)` types
--- into it, `leaks()` says what is left running, and `track_timers()` counts
--- timers for it.
---@return mochi.devkit.check
function M.check()
	return require("mochi.devkit.check") --[[@as mochi.devkit.check]]
end

return M

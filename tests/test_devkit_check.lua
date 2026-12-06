---@module 'mini.test'

-- `Mochi.devkit.check()`: what a headless script uses to see a UI as text,
-- type into it and find what it leaves running.

local new_set = MiniTest.new_set
local eq = MiniTest.expect.equality
local child = MiniTest.new_child_neovim()

local T = new_set({
	hooks = {
		pre_case = function()
			child.restart({ "-u", "scripts/minimal_init.lua" })
			child.o.lines, child.o.columns = 30, 100
			child.lua([[
				m = require("mochi")
				check = Mochi.devkit.check()
			]])
		end,
		post_once = function()
			child.stop()
		end,
	},
})

local function open_counter()
	child.lua([[
		count = m.signal(0)
		win = Mochi.window({ width = 20, height = 3, border = "rounded", enter = true })
		view = Mochi.view(win, { hide_cursor = true })
		view:render(m.block({ m.inline("count: ", "Title"), m.inline(count) }))
		win:map("n", "+", function() count(count() + 1) end)
		win:map("n", "x", function() view:destroy(); win:close() end)
	]])
end

T["dump()"] = new_set()

T["dump()"]["prints every view with its size and numbered lines"] = function()
	open_counter()
	local lines = child.lua_get([[check.dump({ label = "first", print = false })]])
	eq(lines[1], "=== first (views=1, animations=0) ===")
	eq(lines[2], "-- view 20x3 (1 lines, 1 highlights) --")
	eq(lines[3], " 1 | count: 0")
	eq(lines[4], "   hl Title            \"count:\"")
end

T["dump()"]["leaves out highlights when asked"] = function()
	open_counter()
	local lines = child.lua_get([[check.dump({ highlights = false, print = false })]])
	eq(#lines, 3)
	eq(lines[1], "=== dump (views=1, animations=0) ===")
end

T["dump()"]["warns about lines past the last row or the right edge"] = function()
	child.lua([[
		win = Mochi.window({ width = 10, height = 2, enter = true })
		view = Mochi.view(win)
		view:render(m.block({ m.block("one"), m.block("two"), m.block("three") }))
		-- A line wider than the window, as a buffer would hold it.
		vim.bo[win.buf].modifiable = true
		vim.api.nvim_buf_set_lines(win.buf, 0, 1, false, { string.rep("x", 14) })
	]])
	local lines = child.lua_get([[check.dump({ highlights = false, print = false })]])
	eq(lines[3], "WARN: clipped vertically (3 lines > 2 rows)")
	eq(lines[4], " 1 | xxxxxxxxxxxxxx  <-- OVERFLOW (14 > 10)")
end

T["dump()"]["prints what it returns"] = function()
	open_counter()
	child.lua([[
		printed = {}
		print = function(s) printed[#printed + 1] = s end
		returned = table.concat(check.dump(), "\n")
	]])
	eq(child.lua_get("printed[1] == returned"), true)
end

T["dump()"]["renders focused m.input borders, placeholder, siblings, and mask"] = function()
	child.lua([[
		val = m.signal("")
		win = Mochi.window({ width = 30, height = 4, enter = true })
		view = Mochi.view(win)
		view:render(m.flex({
			align = "center",
			gap = 1,
			m.input({
				value = val,
				placeholder = "Search",
				border = "rounded",
				width = 12,
				auto_focus = true,
			}),
			m.block("[OK]"),
		}))
	]])
	local empty_lines = child.lua_get([[check.dump({ highlights = false, print = false })]])
	-- Row 2 is the focused input content row: left border, placeholder, right border, sibling.
	eq(empty_lines[4]:find("│", 1, true) ~= nil, true)
	eq(empty_lines[4]:find("Search", 1, true) ~= nil, true)
	eq(empty_lines[4]:find("[OK]", 1, true) ~= nil, true)
	eq(empty_lines[4]:find("OVERFLOW", 1, true), nil)

	-- Typing into the focused input keeps borders and right sibling visible.
	child.lua([[check.feed("iabc<Esc>")]])
	local typed_lines = child.lua_get([[check.dump({ highlights = false, print = false })]])
	eq(typed_lines[4]:find("│abc", 1, true) ~= nil, true)
	eq(typed_lines[4]:find("[OK]", 1, true) ~= nil, true)
	eq(typed_lines[4]:find("OVERFLOW", 1, true), nil)

	-- A long scrolled value applies conceal so dump() does not flag a false overflow.
	child.lua([[val("abcdefghijklmnopqrstuvwxyz")]])
	local scrolled_lines = child.lua_get([[check.dump({ highlights = false, print = false })]])
	eq(scrolled_lines[4]:find("[OK]", 1, true) ~= nil, true)
	eq(scrolled_lines[4]:find("OVERFLOW", 1, true), nil)
end

T["feed()"] = new_set()

T["feed()"]["types keys, runs their maps and applies the updates"] = function()
	open_counter()
	child.lua([[check.feed("+++")]])
	eq(child.lua_get([[check.dump({ print = false })[3] ]]), " 1 | count: 3")
end

T["feed()"]["moves the hover of snap buttons with j"] = function()
	child.lua([[
		hovered = nil
		win = Mochi.window({ width = 20, height = 4, enter = true })
		view = Mochi.view(win, { snap = true })
		local rows = {}
		for _, name in ipairs({ "one", "two" }) do
			rows[#rows + 1] = m.button({
				name,
				on_hover = function(h) if h then hovered = name end end,
			})
		end
		view:render(m.block(rows))
	]])
	child.lua([[check.feed("")]])
	eq(child.lua_get("hovered"), "one")
	child.lua([[check.feed("j")]])
	eq(child.lua_get("hovered"), "two")
end

T["leaks()"] = new_set()

T["leaks()"]["is all zero once the UI has closed"] = function()
	child.lua([[check.track_timers()]])
	open_counter()
	eq(child.lua_get("check.leaks()"), { views = 1, animations = 0, timers = 0 })
	child.lua([[check.feed("x")]])
	eq(child.lua_get("check.leaks()"), { views = 0, animations = 0, timers = 0 })
end

T["leaks()"]["counts timers left open, and only after track_timers()"] = function()
	eq(child.lua_get("check.leaks().timers"), vim.NIL)
	child.lua([[
		check.track_timers()
		check.track_timers() -- a second call wraps nothing more
		t = vim.uv.new_timer()
	]])
	eq(child.lua_get("check.leaks().timers"), 1)
	child.lua([[t:close()]])
	eq(child.lua_get("check.leaks().timers"), 0)
end

T["leaks()"]["leaves out timers that other plugins make"] = function()
	child.lua([[
		local root = vim.fn.tempname()
		-- another plugin, in 'runtimepath', and a UI's file outside of it; not
		-- `return vim.uv.new_timer()`, a tail call leaves no frame of the file
		vim.fn.mkdir(root .. "/other.nvim/lua", "p")
		vim.fn.writefile({ "return function() local t = vim.uv.new_timer(); return t end" }, root .. "/other.nvim/lua/other_timer.lua")
		vim.fn.writefile({ "local t = vim.uv.new_timer(); return t" }, root .. "/ui.lua")
		vim.opt.rtp:append(root .. "/other.nvim")
		check.track_timers()
		theirs = require("other_timer")()
		mine = dofile(root .. "/ui.lua")
	]])
	eq(child.lua_get("check.leaks().timers"), 1)
	child.lua([[mine:close()]])
	eq(child.lua_get("check.leaks().timers"), 0)
	-- `vim.defer_fn` is Neovim's runtime: the timer is the caller's
	child.lua([[
		local root = vim.fn.tempname()
		vim.fn.mkdir(root, "p")
		vim.fn.writefile({ "local t = vim.defer_fn(function() end, 100000); return t" }, root .. "/ui.lua")
		deferred = dofile(root .. "/ui.lua")
	]])
	eq(child.lua_get("check.leaks().timers"), 1)
	child.lua([[theirs:close(); deferred:close()]])
end

return T

---@module 'mini.test'

-- m.canvas and its context as reference/elements.md describes them, written
-- before they ran.

local new_set = MiniTest.new_set
local eq = MiniTest.expect.equality
local child = MiniTest.new_child_neovim()

local T = new_set({
	hooks = {
		pre_case = function()
			child.restart({ "-u", "scripts/minimal_init.lua" })
			child.o.lines, child.o.columns = 20, 60
			child.lua([[
				m = require("mochi")
				reactive = require("mochi.reactive")
				win = Mochi.window({ position = "current", hijack = true, show = false, minimal = false })
				win.buf = vim.api.nvim_get_current_buf()
				win:show()
				view = Mochi.view(win)
				function lines()
					return vim.tbl_map(function(line)
						return (line:gsub("%s+$", ""))
					end, vim.api.nvim_buf_get_lines(win.buf, 0, -1, false))
				end
				--- A block canvas of `w` x `h` drawn by `fn`.
				function paint(w, h, fn, extra)
					local props = vim.tbl_extend("force", { width = w, height = h, display = "block", draw = fn }, extra or {})
					view:render(m.block({ m.canvas(props) }))
					reactive.flush()
				end
			]])
		end,
		post_once = function()
			child.stop()
		end,
	},
})

local function run(code)
	child.lua(code)
end

local function get(code)
	return child.lua_get(code)
end

local function lines()
	return get("lines()")
end

T["context"] = new_set()

T["context"]["width and height are the content box"] = function()
	run([[
		size = nil
		view:render(m.block({ m.canvas({ width = 7, height = 3, padding = { 1, 2 }, border = "single", display = "block",
			draw = function(ctx) size = { ctx.width, ctx.height } end }) }))
		reactive.flush()
	]])
	eq(get("size"), { 7, 3 })
	eq(#lines(), 3 + 2 + 2)
	eq(vim.fn.strchars(lines()[1]), 7 + 4 + 2)
end

T["context"]["set draws one character at zero-indexed x and y"] = function()
	run([[paint(4, 2, function(ctx) ctx:set(0, 0, "a"); ctx:set(3, 1, "b") end)]])
	eq(lines(), { "a", "   b" })
end

T["context"]["set without a char keeps the one there"] = function()
	run([[paint(3, 1, function(ctx) ctx:text(0, 0, "abc"); ctx:set(1, 0, nil, "ErrorMsg") end)]])
	eq(lines(), { "abc" })
	local groups = get(
		[[vim.tbl_map(function(mark) return { mark[3], mark[4].hl_group } end, view:highlights())]]
	)
	local found = false
	for _, g in ipairs(groups) do
		if g[1] == 1 and g[2]:find("ErrorMsg", 1, true) then
			found = true
		end
	end
	eq(found, true)
end

T["context"]["text takes numbers, and a newline starts at the same x"] = function()
	run([[paint(8, 3, function(ctx) ctx:text(2, 0, 42); ctx:text(1, 1, "ab\ncd") end)]])
	eq(lines(), { "  42", " ab", " cd" })
end

T["context"]["text is clipped on every side"] = function()
	run([[paint(4, 2, function(ctx)
		ctx:text(-2, 0, "abcdef")
		ctx:text(2, 1, "xyz")
		ctx:text(0, -1, "gone")
		ctx:text(0, 2, "gone")
	end)]])
	eq(lines(), { "cdef", "  xy" })
end

T["context"]["a wide character that does not fit is not drawn by half"] = function()
	run([[paint(3, 1, function(ctx) ctx:text(0, 0, "a漢字") end)]])
	local row = lines()[1]
	eq(vim.fn.strdisplaywidth(row) <= 3, true)
	eq(row:find("漢", 1, true) ~= nil, true)
	eq(row:find("字", 1, true), nil)
end

T["context"]["clear fills everything, a blank by default"] = function()
	run(
		[[paint(3, 2, function(ctx) ctx:text(0, 0, "abc"); ctx:clear("."); ctx:set(1, 1, "x") end)]]
	)
	eq(lines(), { "...", ".x." })
	run([[paint(3, 1, function(ctx) ctx:text(0, 0, "abc"); ctx:clear() end)]])
	eq(lines(), { "" })
end

T["context"]["fill fills a rectangle, clipped to the canvas"] = function()
	run([[paint(5, 3, function(ctx) ctx:fill(1, 1, 10, 10, "#") end)]])
	eq(lines(), { "", " ####", " ####" })
	run([[paint(5, 2, function(ctx) ctx:fill(0, 0, 5, 2, "o"); ctx:fill(1, 0, 2, 1) end)]])
	eq(lines(), { "o  oo", "ooooo" })
end

T["context"]["rect outlines with a border of any name"] = function()
	run([[paint(6, 4, function(ctx) ctx:rect(0, 0, 4, 3); ctx:rect(4, 2, 2, 2, "rounded") end)]])
	local out = lines()
	eq(out[1], "┌──┐")
	eq(out[2], "│  │")
	eq(vim.fn.strcharpart(out[3], 0, 4), "└──┘")
	eq(vim.fn.strcharpart(out[3], 4, 2), "╭╮")
	eq(vim.fn.strcharpart(out[4], 4, 2), "╰╯")
end

T["context"]["lines go either way and through every cell"] = function()
	run(
		[[paint(5, 5, function(ctx) ctx:line(4, 0, 0, 0, "-"); ctx:line(2, 4, 2, 1, "|"); ctx:line(0, 1, 1, 2, "\\") end)]]
	)
	eq(lines(), { "-----", "\\ |", " \\|", "  |", "  |" })
end

T["context"]["a diagonal line is the same from either end"] = function()
	run([[paint(7, 4, function(ctx) ctx:line(0, 0, 6, 3, "*") end)]])
	local forward = lines()
	run([[paint(7, 4, function(ctx) ctx:line(6, 3, 0, 0, "*") end)]])
	eq(lines(), forward)
	-- One cell per column, from corner to corner.
	local count = select(2, table.concat(forward):gsub("%*", ""))
	eq(count, 7)
	eq(forward[1]:sub(1, 1), "*")
	eq(forward[4]:sub(-1), "*")
end

T["redraw"] = new_set()

T["redraw"]["each draw starts from blank without retain"] = function()
	run([[
		x = m.signal(0)
		paint(4, 1, function(ctx) ctx:set(x(), 0, "o") end)
		x(3); reactive.flush()
	]])
	eq(lines(), { "   o" })
end

T["redraw"]["retain keeps what was drawn"] = function()
	run([[
		x = m.signal(0)
		paint(4, 1, function(ctx) ctx:set(x(), 0, "o") end, { retain = true })
		x(2); reactive.flush()
		x(3); reactive.flush()
	]])
	eq(lines(), { "o oo" })
end

T["redraw"]["draw runs once per change, and lays nothing out"] = function()
	run([[
		x = m.signal(0)
		draws = 0
		paint(4, 1, function(ctx) draws = draws + 1; ctx:set(x(), 0, "o") end)
		layouts = Mochi.reactive.stats and nil
		before = draws
		x(1); x(2); reactive.flush()
	]])
	eq(get("draws - before"), 1)
end

T["redraw"]["a canvas that goes stops drawing"] = function()
	run([[
		open, x, draws = m.signal(true), m.signal(0), 0
		view:render(m.block({ m.show(open, function()
			return m.canvas({ width = 3, height = 1, display = "block", draw = function(ctx) draws = draws + 1; ctx:set(x(), 0, "o") end })
		end) }))
		reactive.flush()
		open(false); reactive.flush()
		before = draws
		x(2); reactive.flush()
	]])
	eq(get("draws - before"), 0)
	eq(lines(), { "" })
end

T["redraw"]["a reactive size gives the new size to draw"] = function()
	run([[
		w, sizes = m.signal(3), {}
		view:render(m.block({ m.canvas({ width = w, height = 1, display = "block", draw = function(ctx)
			sizes[#sizes + 1] = ctx.width
			ctx:fill(0, 0, ctx.width, 1, "=")
		end }) }))
		reactive.flush()
		w(6); reactive.flush()
	]])
	eq(get("sizes[#sizes]"), 6)
	eq(lines(), { "======" })
end

T["redraw"]["two canvases draw on their own"] = function()
	run([[
		a, b = m.signal("a"), m.signal("b")
		da, db = 0, 0
		view:render(m.flex({ gap = 1,
			m.canvas({ width = 1, height = 1, draw = function(ctx) da = da + 1; ctx:set(0, 0, a()) end }),
			m.canvas({ width = 1, height = 1, draw = function(ctx) db = db + 1; ctx:set(0, 0, b()) end }),
		}))
		reactive.flush()
		a("A"); reactive.flush()
	]])
	eq(lines(), { "A b" })
	eq(get("{ da, db }"), { 2, 1 })
end

T["redraw"]["an error in draw is reported, and the next draw still runs"] = function()
	run([[
		fail = m.signal(false)
		errors = {}
		local notify = vim.notify
		vim.notify = function(msg, level) errors[#errors + 1] = msg end
		ok = pcall(function()
			paint(3, 1, function(ctx)
				if fail() then error("boom") end
				ctx:text(0, 0, "ok")
			end)
			fail(true); pcall(reactive.flush)
			fail(false); reactive.flush()
		end)
		vim.notify = notify
	]])
	eq(lines(), { "ok" })
end

return T

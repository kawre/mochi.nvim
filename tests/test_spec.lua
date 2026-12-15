---@module 'mini.test'

-- What the documentation promises, written down before it was run: each case
-- is the behaviour `api.md` and CSS describe, so a failure here is a bug or a
-- promise the docs should not make.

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
				function render(el) view:render(el); reactive.flush() end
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

local function lines()
	return child.lua_get("lines()")
end

T["flex"] = new_set()

T["flex"]["justify places the items along the row"] = function()
	run([[render(m.block({
		m.flex({ width = 12, justify = "between", m.inline("a"), m.inline("b") }),
		m.flex({ width = 12, justify = "end", m.inline("ab") }),
		m.flex({ width = 12, justify = "center", m.inline("ab") }),
		m.flex({ width = 12, justify = "around", m.inline("a"), m.inline("b") }),
		m.flex({ width = 12, justify = "evenly", m.inline("a"), m.inline("b") }),
	}))]])
	eq(lines(), {
		"a          b",
		"          ab",
		"     ab",
		-- Around: 2.5 cells, then 7.5 and the a; evenly: 3.3, then 6.7 and the
		-- a. Each to the nearest cell, as a browser draws it, halves left.
		"  a     b",
		"   a    b",
	})
end

T["flex"]["gap goes between the items, not around them"] = function()
	run([[render(m.flex({ gap = 2, m.inline("a"), m.inline("b"), m.inline("c") }))]])
	eq(lines(), { "a  b  c" })
end

T["flex"]["a column puts each item on its own row, with gap rows between"] = function()
	run([[render(m.flex({ direction = "column", gap = 1, m.inline("a"), m.inline("b") }))]])
	eq(lines(), { "a", "", "b" })
end

T["flex"]["reverse turns the order around, from the far end as row-reverse"] = function()
	run(
		[[render(m.flex({ width = 10, reverse = true, gap = 1, m.inline("a"), m.inline("b"), m.inline("c") }))]]
	)
	eq(lines(), { "     c b a" })
end

T["flex"]["grow shares what is left by its factors"] = function()
	run([[render(m.flex({ width = 30,
		m.block({ grow = 1, basis = 0, border = "single", "a" }),
		m.block({ grow = 2, basis = 0, border = "single", "b" }),
	}))]])
	local top = lines()[1]
	eq(vim.fn.strchars(top), 30)
	eq(
		top,
		"┌────────┐┌──────────────────┐"
	)
end

T["flex"]["align centers a short item against a tall one"] = function()
	run([[render(m.flex({ align = "center", gap = 1,
		m.block({ m.block("1"), m.block("2"), m.block("3") }),
		m.inline("x"),
	}))]])
	local out = lines()
	eq(#out >= 3, true)
	eq(out[2]:find("x", 1, true) ~= nil, true)
	eq(out[1]:find("x", 1, true), nil)
end

T["flex"]["wrap moves what does not fit to the next row"] = function()
	run(
		[[render(m.flex({ width = 7, wrap = true, gap = 1, m.inline("aaa"), m.inline("bbb"), m.inline("ccc") }))]]
	)
	-- gap is between rows too, as in CSS.
	eq(lines(), { "aaa bbb", "", "ccc" })
end

T["flex"]["between with a cut title and a clock keeps the clock whole"] = function()
	run([[render(m.flex({ width = 20, justify = "between",
		m.block({ "a very long title indeed", white_space = "nowrap", overflow_x = "hidden", text_overflow = "…", grow = 1, basis = 0 }),
		m.block({ "12:30", white_space = "nowrap" }),
	}))]])
	local row = lines()[1]
	eq(vim.fn.strdisplaywidth(row), 20)
	eq(row:sub(-5), "12:30")
	eq(row:find("…", 1, true) ~= nil, true)
end

T["box"] = new_set()

T["box"]["padding in CSS order: one number, then y and x"] = function()
	run([[render(m.block({
		m.block({ padding = { 1, 2 }, "x" }),
		m.block({ padding = 1, border = "single", width = 3, "y" }),
	}))]])
	eq(lines(), {
		"",
		"  x",
		"",
		"┌─────┐",
		"│     │",
		"│ y   │",
		"│     │",
		"└─────┘",
	})
end

T["box"]["width is the content box: padding and border go around it"] = function()
	run([[render(m.block({ width = 4, padding = { 0, 1 }, border = "rounded", "ab" }))]])
	eq(lines(), { "╭──────╮", "│ ab   │", "╰──────╯" })
end

T["box"]["margin moves the box"] = function()
	run(
		[[render(m.block({ m.block({ margin_left = 3, "x" }), m.block({ margin_top = 1, "y" }) }))]]
	)
	eq(lines(), { "   x", "", "y" })
end

T["box"]["vertical margins collapse"] = function()
	run([[render(m.block({
		m.block({ margin_bottom = 2, "a" }),
		m.block({ margin_top = 1, "b" }),
	}))]])
	eq(lines(), { "a", "", "", "b" })
end

T["box"]["a fixed height cuts what overflows when hidden"] = function()
	run([[render(m.block({
		m.block({ height = 2, overflow_y = "hidden", m.block("1"), m.block("2"), m.block("3") }),
		m.block("after"),
	}))]])
	eq(lines(), { "1", "2", "after" })
end

T["box"]["border sides draw only the sides named"] = function()
	run(
		[[render(m.block({ width = 3, border = "single", border_sides = { "top", "bottom" }, "abc" }))]]
	)
	eq(lines(), { "───", "abc", "───" })
end

T["text"] = new_set()

T["text"]["text_overflow marks where nowrap text is cut"] = function()
	run(
		[[render(m.block({ width = 8, white_space = "nowrap", overflow_x = "hidden", text_overflow = "…", "abcdefghijkl" }))]]
	)
	eq(lines(), { "abcdefg…" })
end

T["text"]["the ellipsis does not split a wide character"] = function()
	run(
		[[render(m.block({ width = 7, white_space = "nowrap", overflow_x = "hidden", text_overflow = "…", "漢字漢字漢字" }))]]
	)
	local row = lines()[1]
	eq(vim.fn.strdisplaywidth(row) <= 7, true)
	eq(row, "漢字漢…")
end

T["text"]["text that fits gets no ellipsis"] = function()
	run(
		[[render(m.block({ width = 8, white_space = "nowrap", overflow_x = "hidden", text_overflow = "…", "abcdefgh" }))]]
	)
	eq(lines(), { "abcdefgh" })
end

T["text"]["text wraps at spaces within its width"] = function()
	run([[render(m.block({ width = 10, "one two three four five" }))]])
	eq(lines(), { "one two", "three four", "five" })
end

T["text"]["a word longer than the width is broken"] = function()
	run([[render(m.block({ width = 4, "abcdefghij" }))]])
	eq(lines(), { "abcd", "efgh", "ij" })
end

T["text"]["a line break in the text starts a new line"] = function()
	run([[render(m.block({ "one\ntwo" }))]])
	eq(lines(), { "one", "two" })
end

T["text"]["inline runs sit side by side on one line"] = function()
	run([[render(m.block({ m.inline("one"), m.inline(" "), m.inline("two"), 3, " ", 4.5 }))]])
	eq(lines(), { "one two3 4.5" })
end

T["grid"] = new_set()

T["grid"]["columns of fixed and fractional widths"] = function()
	run([[render(m.grid({ width = 20, columns = { 4, "1fr", "1fr" },
		m.block("a"), m.block("b"), m.block("c"),
		m.block("d"), m.block("e"), m.block("f"),
	}))]])
	eq(lines(), { "a   b       c", "d   e       f" })
end

T["grid"]["an item can span columns"] = function()
	run([[render(m.grid({ width = 12, columns = { "1fr", "1fr", "1fr" },
		m.block({ column_span = 2, "wide" }), m.block("c"),
		m.block("d"), m.block("e"), m.block("f"),
	}))]])
	eq(lines(), { "wide    c", "d   e   f" })
end

T["position"] = new_set()

T["position"]["absolute sits against the nearest relative box"] = function()
	run([[render(m.block({
		m.block("first"),
		m.block({ position = "relative", width = 20, height = 3, border = "single",
			m.block({ position = "absolute", top = 1, left = 5, "abs" }),
		}),
	}))]])
	local out = lines()
	-- As in CSS, top and left are from inside the border: row 1 of the box is
	-- its border, so top = 1 is the row under the first inside it.
	eq(vim.fn.strcharpart(out[2], 0, 1), "┌")
	eq(vim.fn.strcharpart(out[4], 0, 1), "│")
	eq(vim.fn.strcharpart(out[4], 6, 3), "abs")
end

T["position"]["absolute with right and bottom goes to the far corner"] = function()
	run([[render(m.block({ position = "relative", width = 10, height = 3,
		m.block({ position = "absolute", right = 0, bottom = 0, "x" }),
	}))]])
	local out = lines()
	eq(#out, 3)
	eq(out[3], "         x")
end

T["control flow"] = new_set()

T["control flow"]["show swaps content and fallback as the signal changes"] = function()
	run([[
		open = m.signal(false)
		render(m.block({ m.block("top"), m.show(open, m.block("content"), m.block("fallback")), m.block("bottom") }))
	]])
	eq(lines(), { "top", "fallback", "bottom" })
	run([[open(true); reactive.flush()]])
	eq(lines(), { "top", "content", "bottom" })
	run([[open(false); reactive.flush()]])
	eq(lines(), { "top", "fallback", "bottom" })
end

T["control flow"]["each keeps the state of rows that stay, by key"] = function()
	run([[
		items = m.signal({ { id = 1, name = "a" }, { id = 2, name = "b" }, { id = 3, name = "c" } })
		mounts = 0
		local Row = m.component(function(props)
			mounts = mounts + 1
			local count = m.signal(0)
			counts = counts or {}
			counts[props.id] = count
			return m.block({ function() return props.name() .. count() end })
		end)
		render(m.block({ m.each(items, function(item)
			return Row({ id = item().id, name = function() return item().name end })
		end, { key = function(item) return item.id end }) }))
		counts[2](5)
		reactive.flush()
	]])
	eq(lines(), { "a0", "b5", "c0" })
	run([[items({ { id = 3, name = "c" }, { id = 2, name = "B" } }); reactive.flush()]])
	eq(lines(), { "c0", "B5" })
	eq(child.lua_get("mounts"), 3)
end

T["control flow"]["each passes a one-based index that follows the order"] = function()
	run([[
		items = m.signal({ "x", "y" })
		render(m.block({ m.each(items, function(item, index)
			return m.block({ function() return index() .. ":" .. item() end })
		end) }))
	]])
	eq(lines(), { "1:x", "2:y" })
	run([[items({ "y", "x", "z" }); reactive.flush()]])
	eq(lines(), { "1:y", "2:x", "3:z" })
end

T["control flow"]["a function child updates alone"] = function()
	run([[
		name = m.signal("one")
		outer = 0
		local App = m.component(function()
			outer = outer + 1
			return m.block({ "Name: ", function() return name() end })
		end)
		render(App())
		name("two")
		reactive.flush()
	]])
	eq(lines(), { "Name: two" })
	eq(child.lua_get("outer"), 1)
end

T["control flow"]["provide and inject pass a value down through components"] = function()
	run([[
		local Leaf = m.component(function()
			return m.block({ "theme " .. m.inject("theme", "none") })
		end)
		local Mid = m.component(function()
			return m.block({ Leaf() })
		end)
		local Root = m.component(function()
			m.provide("theme", "dark")
			return m.block({ Mid(), })
		end)
		render(m.block({ Root(), Leaf() }))
	]])
	eq(lines(), { "theme dark", "theme none" })
end

T["control flow"]["cleanups of a component run when it goes"] = function()
	run([[
		open = m.signal(true)
		cleaned = 0
		local Part = m.component(function()
			m.on_cleanup(function() cleaned = cleaned + 1 end)
			return m.block("part")
		end)
		render(m.block({ m.show(open, function() return Part() end) }))
		open(false)
		reactive.flush()
	]])
	eq(child.lua_get("cleaned"), 1)
	eq(lines(), { "" })
end

T["style"] = new_set()

T["style"]["a style is a group or a table, and a child adds to its parent's"] = function()
	run([[
		render(m.block({ style = { bg = "#112233" }, m.inline({ "x", style = { fg = "#ffffff" } }), m.inline("y", "ErrorMsg") }))
		groups = {}
		for _, mark in ipairs(view:highlights()) do
			local name = mark[4].hl_group
			groups[#groups + 1] = { col = mark[3], hl = vim.api.nvim_get_hl(0, { name = name, link = false }) }
		end
	]])
	-- Under the x: the parent's bg, and its own fg laid over it.
	local fg, bg
	for _, g in ipairs(child.lua_get("groups")) do
		if g.col == 0 then
			fg = fg or g.hl.fg
			bg = bg or g.hl.bg
		end
	end
	eq({ fg, bg }, { 0xffffff, 0x112233 })
end

T["view"] = new_set()

T["view"]["rows and cols are the window's"] = function()
	eq(child.lua_get("{ view:rows(), view:columns() }"), {
		child.lua_get("vim.api.nvim_win_get_height(win.win)"),
		child.lua_get("vim.api.nvim_win_get_width(win.win)"),
	})
end

T["view"]["render again replaces what it shows"] = function()
	run([[render(m.block("one")); render(m.block({ m.block("two"), m.block("three") }))]])
	eq(lines(), { "two", "three" })
end

T["view"]["destroy leaves no view and no effects behind"] = function()
	run([[
		count = m.signal(0)
		runs = 0
		render(m.block({ function() runs = runs + 1; return tostring(count()) end }))
		view:destroy()
		count(1)
		reactive.flush()
	]])
	eq(child.lua_get("runs"), 1)
	eq(child.lua_get("vim.tbl_contains(vim.tbl_values(Mochi.views or {}), view)"), false)
end

return T

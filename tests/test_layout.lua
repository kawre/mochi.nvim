---@module 'mini.test'

local new_set = MiniTest.new_set
local eq = MiniTest.expect.equality
local child = MiniTest.new_child_neovim()

local T = new_set({
	hooks = {
		pre_case = function()
			child.restart({ "-u", "scripts/minimal_init.lua" })
			child.o.lines, child.o.columns = 30, 100
			child.lua([[
				require("mochi")
				prompt = Mochi.window({ show = false, enter = false })
				list = Mochi.window({ show = false, enter = false })
				layout = Mochi.layout({
					wins = { prompt = prompt, list = list },
					-- Shown below rather than on the next turn of the loop.
					show = false,
					layout = {
						box = "vertical",
						border = "rounded",
						title = " a layout ",
						{ win = "prompt", height = 1, border = "bottom" },
						{ win = "list" },
					},
				})
				layout:show()
				-- Whether each window of the layout is hidden, the box's own
				-- window first.
				function hidden()
					local out = {}
					for _, win in ipairs({ layout.root, prompt, list }) do
						if win:win_valid() then
							out[#out + 1] = vim.api.nvim_win_get_config(win.win).hide == true
						else
							out[#out + 1] = "closed"
						end
					end
					return out
				end
			]])
		end,
		post_once = function()
			child.stop()
		end,
	},
})

T["hide"] = new_set()

T["hide"]["hides every window and keeps them open"] = function()
	eq(child.lua_get("hidden()"), { false, false, false })
	child.lua("layout:hide()")
	eq(child.lua_get("hidden()"), { true, true, true })
	eq(child.lua_get("layout:valid()"), true)
end

T["hide"]["show brings back what hide hid"] = function()
	child.lua("layout:hide()")
	child.lua("layout:show()")
	eq(child.lua_get("hidden()"), { false, false, false })
end

T["hide"]["show after hide lays the windows out for the editor's new size"] = function()
	-- Without a width of its own, the layout takes the editor, its border aside.
	eq(child.lua_get("vim.api.nvim_win_get_width(layout.root.win)"), 98)
	child.lua("layout:hide()")
	child.o.columns = 60
	child.lua("layout:show()")
	eq(child.lua_get("hidden()"), { false, false, false })
	eq(child.lua_get("vim.api.nvim_win_get_width(layout.root.win)"), 58)
end

T["hide"]["show on a layout that shows changes nothing"] = function()
	local before = child.lua_get("{ layout.root.win, prompt.win, list.win }")
	child.lua("layout:show()")
	eq(child.lua_get("{ layout.root.win, prompt.win, list.win }"), before)
	eq(child.lua_get("hidden()"), { false, false, false })
end

T["boxes"] = new_set()

--- Where a window of the layout is on the screen, and its size, without border.
local function geom(name)
	return child.lua_get(([[(function(win)
		if not win:win_valid() then return "closed" end
		local pos = vim.api.nvim_win_get_position(win.win)
		return { row = pos[1], col = pos[2], width = vim.api.nvim_win_get_width(win.win), height = vim.api.nvim_win_get_height(win.win) }
	end)(%s)]]):format(name))
end

--- A new layout in place of the one of the hook.
local function make(spec)
	child.lua(([[
		layout:close()
		a = Mochi.window({ show = false, enter = false })
		b = Mochi.window({ show = false, enter = false })
		updates = {}
		local opts = %s
		opts.wins = { a = a, b = b }
		opts.show = false
		opts.on_update_pre = function() updates[#updates + 1] = "pre" end
		opts.on_update = function() updates[#updates + 1] = "post" end
		layout = Mochi.layout(opts)
		layout:show()
	]]):format(spec))
end

T["boxes"]["a vertical box puts its windows one above the other, at the size asked"] = function()
	make(
		[[{ layout = { box = "vertical", width = 0.6, height = 0.6, { win = "a", height = 2 }, { win = "b" } } }]]
	)
	local top, bottom = geom("a"), geom("b")
	eq(top.height, 2)
	eq(top.width, 60)
	eq(bottom.width, 60)
	eq(bottom.row, top.row + 2)
	eq(top.height + bottom.height, 18)
	eq(top.col, bottom.col)
	-- Centered in the editor.
	eq(top.col, 20)
end

T["boxes"]["a horizontal box puts them side by side, by fraction or columns"] = function()
	make(
		[[{ layout = { box = "horizontal", width = 80, height = 10, { win = "a", width = 0.25 }, { win = "b" } } }]]
	)
	local left, right = geom("a"), geom("b")
	eq(left.width, 20)
	eq(right.width, 60)
	eq(right.col, left.col + 20)
	eq(left.row, right.row)
	eq(left.height, 10)
	eq(right.height, 10)
end

T["boxes"]["borders take their room out of the box"] = function()
	make([[{ layout = { box = "vertical", width = 40, height = 12, border = "rounded",
		{ win = "a", height = 1, border = "bottom" }, { win = "b" } } }]])
	local top, bottom = geom("a"), geom("b")
	eq(top.width, 40)
	eq(top.height, 1)
	-- Below the prompt and its bottom border.
	eq(bottom.row, top.row + 2)
	eq(top.height + 1 + bottom.height, 12)
end

T["boxes"]["fullscreen takes the whole editor"] = function()
	make(
		[[{ fullscreen = true, layout = { box = "vertical", width = 0.5, height = 0.5, { win = "a", height = 1 }, { win = "b" } } }]]
	)
	local top, bottom = geom("a"), geom("b")
	eq(top.col, 0)
	eq(top.width, 100)
	eq(top.row, 0)
	-- All rows but the command line's.
	eq(top.height + bottom.height, 30 - child.o.cmdheight)
end

T["boxes"]["position right is a column along the right edge"] = function()
	make(
		[[{ layout = { box = "vertical", position = "right", width = 30, { win = "a", height = 1 }, { win = "b" } } }]]
	)
	local top = geom("a")
	eq(top.width, 30)
	eq(top.col + top.width, 100)
end

T["boxes"]["laying out calls on_update_pre, then on_update"] = function()
	make(
		[[{ layout = { box = "vertical", width = 40, height = 10, { win = "a", height = 1 }, { win = "b" } } }]]
	)
	eq(child.lua_get("updates"), { "pre", "post" })
end

T["boxes"]["a second layout opens above the first"] = function()
	make(
		[[{ layout = { box = "vertical", width = 40, height = 10, { win = "a", height = 1 }, { win = "b" } } }]]
	)
	child.lua([[
		c = Mochi.window({ show = false, enter = false })
		second = Mochi.layout({ wins = { c = c }, show = false, layout = { box = "vertical", width = 20, height = 4, { win = "c" } } })
		second:show()
	]])
	eq(
		child.lua_get(
			"vim.api.nvim_win_get_config(c.win).zindex > vim.api.nvim_win_get_config(b.win).zindex"
		),
		true
	)
	child.lua("second:close()")
end

T["toggle"] = new_set()

T["toggle"]["takes a window out and gives its room to the rest, then puts it back"] = function()
	make(
		[[{ layout = { box = "vertical", width = 40, height = 10, { win = "a", height = 3 }, { win = "b" } } }]]
	)
	eq(geom("b").height, 7)
	child.lua(
		[[toggled = {}; layout:toggle("a", nil, function(enabled) toggled[#toggled + 1] = enabled end)]]
	)
	eq(geom("a"), "closed")
	eq(geom("b").height, 10)
	eq(child.lua_get([[{ layout:is_hidden("a"), layout:is_enabled("a") }]]), { true, false })

	child.lua([[layout:toggle("a", true, function(enabled) toggled[#toggled + 1] = enabled end)]])
	eq(geom("a").height, 3)
	eq(geom("b").height, 7)
	eq(child.lua_get("toggled"), { false, true })
end

T["toggle"]["asking for the state it is in changes nothing"] = function()
	make(
		[[{ layout = { box = "vertical", width = 40, height = 10, { win = "a", height = 3 }, { win = "b" } } }]]
	)
	child.lua([[
		calls = 0
		updates = {}
		layout:toggle("a", true, function() calls = calls + 1 end)
	]])
	eq(child.lua_get("calls"), 0)
	eq(child.lua_get("updates"), {})
end

T["toggle"]["a window hidden from the start is shown by toggle"] = function()
	make(
		[[{ hidden = { "a" }, layout = { box = "vertical", width = 40, height = 10, { win = "a", height = 3 }, { win = "b" } } }]]
	)
	eq(geom("a"), "closed")
	eq(geom("b").height, 10)
	child.lua([[layout:toggle("a")]])
	eq(geom("a").height, 3)
end

T["resize"] = new_set()

T["resize"]["the layout follows the editor's size"] = function()
	make(
		[[{ layout = { box = "vertical", width = 0.5, height = 0.5, { win = "a", height = 1 }, { win = "b" } } }]]
	)
	eq(geom("a").width, 50)
	child.o.columns = 60
	child.lua([[vim.wait(500, function() return vim.api.nvim_win_get_width(a.win) == 30 end, 10)]])
	eq(geom("a").width, 30)
	eq(geom("a").col, 15)
end

T["close"] = new_set()

T["close"]["closing one window closes the layout and all of its windows"] = function()
	make(
		[[{ layout = { box = "vertical", width = 40, height = 10, border = "rounded", { win = "a", height = 1 }, { win = "b" } } }]]
	)
	child.lua([[vim.api.nvim_win_close(b.win, true)]])
	child.lua([[vim.wait(200, function() return layout.closed end, 10)]])
	eq(child.lua_get("layout.closed"), true)
	eq(geom("a"), "closed")
	eq(child.lua_get("layout:valid()"), false)
end

T["close"]["with wins = false its windows go back to their own options"] = function()
	make(
		[[{ layout = { box = "vertical", width = 40, height = 10, { win = "a", height = 1 }, { win = "b" } } }]]
	)
	child.lua([[
		before = vim.deepcopy(layout.win_opts.a)
		layout:close({ wins = false })
		layout:close()
	]])
	eq(child.lua_get("vim.deep_equal(a.opts, before)"), true)
	eq(child.lua_get("layout.closed"), true)
end

return T

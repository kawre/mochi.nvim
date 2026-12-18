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
				vim.o.termguicolors = true
				vim.api.nvim_set_hl(0, "Normal", { fg = "#cdd6f4", bg = "#1e1e2e" })
				function floats()
					local list = {}
					for _, win in ipairs(vim.api.nvim_list_wins()) do
						local config = vim.api.nvim_win_get_config(win)
						if config.relative ~= "" then
							list[#list + 1] = { win = win, z = config.zindex, ft = vim.bo[vim.api.nvim_win_get_buf(win)].filetype }
						end
					end
					return list
				end
				function backdrop()
					for _, float in ipairs(floats()) do
						if float.ft == "mochi_backdrop" then return float end
					end
				end
			]])
		end,
		post_once = function()
			child.stop()
		end,
	},
})

T["close"] = new_set()

T["close"]["a view that keeps changing while closed shows where it got to"] = function()
	child.lua([[
		m = require("mochi")
		reactive = require("mochi.reactive")
		errors = {}
		vim.notify = function(msg, level)
			if level == vim.log.levels.ERROR then errors[#errors + 1] = tostring(msg) end
		end
		win = Mochi.window({ position = "bottom", height = 5 })
		view = Mochi.view(win)
		state = m.signal("queued")
		view:render(m.block(function() return "judge: " .. state() end))
		reactive.flush()
		before = vim.api.nvim_buf_get_lines(win.buf, 0, 1, false)[1]

		-- As the judge goes on after the console is closed.
		win:close()
		state("judging")
		reactive.flush()
		state("done")
		reactive.flush()
		vim.wait(50, function() return false end, 5)

		win:show()
		reactive.flush()
		vim.wait(50, function() return false end, 5)
		after = vim.api.nvim_buf_get_lines(win.buf, 0, 1, false)[1]
	]])
	eq(child.lua_get("errors"), {})
	eq(child.lua_get("before"), "judge: queued")
	eq(child.lua_get("after"), "judge: done")
end

T["dim"] = new_set()

T["dim"]["dims the windows under it on a transparent background"] = function()
	child.lua([[
		vim.api.nvim_set_hl(0, "Normal", { fg = "#cdd6f4" })
		vim.cmd("doautocmd ColorScheme")
		editor = vim.api.nvim_get_current_win()
		popup = Mochi.window({ width = 0.5, height = 0.5, dim = true, enter = true, text = { "hi" } })
		local ns = vim.api.nvim_get_hl_ns({ winid = editor })
		dimmed_fg = ns > 0 and vim.api.nvim_get_hl(ns, { name = "Normal" }).fg or false
	]])
	-- No float to blend with a background that is not there.
	eq(child.lua_get("backdrop()"), vim.NIL)
	-- The text under it at 60% of its brightness.
	eq(
		child.lua_get("dimmed_fg"),
		child.lua_get(
			"math.floor(0xcd * 0.6) * 65536 + math.floor(0xd6 * 0.6) * 256 + math.floor(0xf4 * 0.6)"
		)
	)

	child.lua("popup:close()")
	eq(child.lua_get("math.max(vim.api.nvim_get_hl_ns({ winid = editor }), 0)"), 0)
end

T["dim"]["lays a backdrop under the popup"] = function()
	child.lua(
		[[popup = Mochi.window({ width = 0.5, height = 0.5, dim = true, enter = true, text = { "hi" } })]]
	)
	eq(child.lua_get("backdrop() ~= nil"), true)
	eq(child.lua_get("backdrop().z < vim.api.nvim_win_get_config(popup.win).zindex"), true)
end

T["dim"]["can be turned off"] = function()
	child.lua([[popup = Mochi.window({ width = 0.5, height = 0.5, dim = false, enter = true })]])
	eq(child.lua_get("backdrop()"), vim.NIL)
end

T["dim"]["dims the floats already open, and gives their colors back"] = function()
	child.lua([[
		first = Mochi.window({ width = 0.8, height = 0.8, dim = false, enter = true, text = { "first" } })
		own_ns = vim.api.nvim_get_hl_ns({ winid = first.win })
		second = Mochi.window({ width = 0.4, height = 0.4, dim = 0.4, enter = true, text = { "second" } })
		first_z = vim.api.nvim_win_get_config(first.win).zindex
		second_z = vim.api.nvim_win_get_config(second.win).zindex
		dimmed_ns = vim.api.nvim_get_hl_ns({ winid = first.win })
		normal = vim.api.nvim_get_hl(dimmed_ns, { name = "Normal" })
		second.win_was = second.win
		second:close()
		restored_ns = vim.api.nvim_get_hl_ns({ winid = first.win })
	]])
	-- Above the first, and the backdrop not over it, which would hide it.
	eq(child.lua_get("second_z > first_z"), true)
	eq(child.lua_get("dimmed_ns ~= 0"), true)
	-- 0.4 dark leaves 60% of each color.
	eq(
		child.lua_get("normal.fg"),
		child.lua_get(
			"math.floor(0xcd * 0.6) * 65536 + math.floor(0xd6 * 0.6) * 256 + math.floor(0xf4 * 0.6)"
		)
	)
	-- Its own again, which its `winhighlight` lives in.
	eq(child.lua_get("restored_ns"), child.lua_get("own_ns"))
end

-- Found by tests/test_properties.lua: `winhighlight` lives in a namespace of
-- the window, which dimming replaced and closing then set to 0.
T["dim"]["gives a float its winhighlight back"] = function()
	child.lua([[
		vim.api.nvim_set_hl(0, "Special", { fg = "#ff0000", bg = "#00ff00" })
		float = vim.api.nvim_open_win(vim.api.nvim_create_buf(false, true), false, {
			relative = "editor", row = 1, col = 1, width = 10, height = 3, zindex = 40,
		})
		vim.wo[float].winhighlight = "Normal:Special"
		own = vim.api.nvim_get_hl_ns({ winid = float })
		popup = Mochi.window({ width = 0.5, height = 0.5, dim = true, enter = true })
		popup:close()
		after = vim.api.nvim_get_hl_ns({ winid = float })
		-- Before Neovim 0.12 the group comes with the colors of what it links to.
		normal_link = vim.api.nvim_get_hl(after, { name = "Normal" }).link
	]])
	eq(child.lua_get("after"), child.lua_get("own"))
	eq(child.lua_get("normal_link"), "Special")
end

T["dim"]["dims a float in the colors its winhighlight gives it"] = function()
	child.lua([[
		vim.api.nvim_set_hl(0, "Special", { fg = "#ff0000", bg = "#00ff00" })
		float = vim.api.nvim_open_win(vim.api.nvim_create_buf(false, true), false, {
			relative = "editor", row = 1, col = 1, width = 10, height = 3, zindex = 40,
		})
		vim.wo[float].winhighlight = "Normal:Special"
		popup = Mochi.window({ width = 0.5, height = 0.5, dim = 0.5, enter = true })
		normal = vim.api.nvim_get_hl(vim.api.nvim_get_hl_ns({ winid = float }), { name = "Normal", link = false })
	]])
	-- Half as bright as Special, not as Normal.
	eq(child.lua_get("normal.fg"), 0x7f0000)
	eq(child.lua_get("normal.bg"), 0x007f00)
end

T["dim"]["keeps a float dimmed while a popup over it is still open"] = function()
	child.lua([[
		float = vim.api.nvim_open_win(vim.api.nvim_create_buf(false, true), false, {
			relative = "editor", row = 1, col = 1, width = 10, height = 3, zindex = 40,
		})
		outer = Mochi.window({ width = 0.6, height = 0.6, dim = true, enter = true })
		dimmed = vim.api.nvim_get_hl_ns({ winid = float })
		inner = Mochi.window({ width = 0.3, height = 0.3, dim = true, enter = true })
		inner:close()
		after_inner = vim.api.nvim_get_hl_ns({ winid = float })
		outer:close()
		after_outer = vim.api.nvim_get_hl_ns({ winid = float })
	]])
	eq(child.lua_get("dimmed ~= 0"), true)
	eq(child.lua_get("after_inner == dimmed"), true)
	eq(child.lua_get("after_outer"), 0)
end

T["dim"]["closing the outer popup first leaves the inner one dimming"] = function()
	child.lua([[
		float = vim.api.nvim_open_win(vim.api.nvim_create_buf(false, true), false, {
			relative = "editor", row = 1, col = 1, width = 10, height = 3, zindex = 40,
		})
		outer = Mochi.window({ width = 0.6, height = 0.6, dim = true, enter = true })
		inner = Mochi.window({ width = 0.3, height = 0.3, dim = true, enter = true })
		dimmed = vim.api.nvim_get_hl_ns({ winid = float })
		outer:close()
		after_outer = vim.api.nvim_get_hl_ns({ winid = float })
		inner:close()
		after_inner = vim.api.nvim_get_hl_ns({ winid = float })
	]])
	eq(child.lua_get("after_outer == dimmed"), true)
	eq(child.lua_get("after_inner"), 0)
end

T["focus"] = new_set()

T["focus"]["closing a popup over a popup gives the cursor back to the one under it"] = function()
	child.lua([[
		main = vim.api.nvim_get_current_win()
		outer = Mochi.window({ width = 0.6, height = 0.6, enter = true })
		inner = Mochi.window({ width = 0.3, height = 0.3, enter = true })
		-- Some other window was visited in between, so the previous one is not the opener.
		vim.api.nvim_set_current_win(main)
		vim.api.nvim_set_current_win(inner.win)
		inner:close()
		after_inner = vim.api.nvim_get_current_win() == outer.win
		outer:close()
		after_outer = vim.api.nvim_get_current_win() == main
	]])
	eq(child.lua_get("after_inner"), true)
	eq(child.lua_get("after_outer"), true)
end

T["focus"]["closing with :q goes back to the window it was opened from"] = function()
	child.lua([[
		vim.cmd("vsplit")
		left = vim.api.nvim_get_current_win()
		vim.cmd("wincmd l")
		right = vim.api.nvim_get_current_win()
		vim.api.nvim_set_current_win(left)
		popup = Mochi.window({ width = 0.5, height = 0.5, enter = true })
	]])
	child.cmd("quit")
	eq(child.lua_get("vim.api.nvim_get_current_win() == left"), true)
end

T["icons"] = new_set()

T["icons"]["follow the nerd_font option, then vim.g.have_nerd_font"] = function()
	child.lua([[
		got = {}
		got[1] = Mochi.util.icon(0xf126, "*")
		vim.g.have_nerd_font = false
		got[2] = Mochi.util.icon(0xf126, "*")
		require("mochi").setup({ nerd_font = true })
		got[3] = Mochi.util.icon(0xf126, "*")
		require("mochi").setup({ nerd_font = false })
		got[4] = Mochi.util.icon("x")
	]])
	eq(child.lua_get("got"), { vim.fn.nr2char(0xf126), "*", vim.fn.nr2char(0xf126), "*" })
end

T["icons"]["a loader that needs a Nerd Font turns into dots without one"] = function()
	child.lua([[
		m = require("mochi")
		vim.g.have_nerd_font = false
		win = Mochi.window({ width = 10, height = 2 })
		view = Mochi.view(win)
		view:render(m.block({ m.loader({ name = "moon" }) }))
		require("mochi.reactive").flush()
		line = vim.api.nvim_buf_get_lines(win.buf, 0, 1, false)[1]
		dots = require("mochi.view.components").loaders.dots.frames
		is_dot = vim.tbl_contains(dots, vim.trim(line))
	]])
	eq(child.lua_get("is_dot"), true)
end

T["help"] = new_set()

T["help"]["? lists every key of the window with its desc, and ? closes the list"] = function()
	child.lua([[
		local m = require("mochi")
		win = Mochi.window({ width = 40, height = 6, border = "rounded", enter = true })
		Mochi.view(win, { snap = true }):render(m.button({ "go", on_press = function() end }))
		win:map("n", "r", function() end, { desc = "refresh" })
	]])
	child.type_keys("?")
	eq(child.lua_get("vim.api.nvim_get_current_win() ~= win.win"), true)
	eq(child.lua_get("vim.api.nvim_buf_get_lines(0, 0, -1, false)"), {
		"",
		"      r   refresh  ",
		"  " .. ("─"):rep(38) .. "  ",
		"      ?   show the keys  ",
		"  Enter   press what is under the cursor  ",
		"      q   close  ",
		"",
	})
	child.type_keys("?")
	eq(child.lua_get("vim.api.nvim_get_current_win() == win.win"), true)
	-- <Esc> and q close it too, and q there leaves the window under it open
	child.type_keys("?", "q")
	eq(child.lua_get("vim.api.nvim_get_current_win() == win.win"), true)
	child.type_keys("?", "<Esc>")
	eq(child.lua_get("vim.api.nvim_get_current_win() == win.win"), true)
end

T["help"]["names keys as a keyboard does, keeps the order they were bound, and the window's own keys below"] = function()
	child.lua([[
		local m = require("mochi")
		win = Mochi.window({ width = 60, height = 6, border = "rounded", enter = true })
		Mochi.view(win):render(m.component(function()
			m.use_key("x", function() end, { desc = "toggle" })
			m.use_key("<C-r>", function() end, { desc = "refresh" })
			m.use_key("<S-Tab>", function() end, { desc = "back" })
			m.use_key("gg", function() end)
			-- The press, taken by the content, is the content's key now.
			m.use_key("<CR>", function() end, { desc = "restart" })
			return m.block("x")
		end)())
		require("mochi.reactive").flush()
	]])
	child.type_keys("?")
	local lines = child.lua_get("vim.api.nvim_buf_get_lines(0, 0, -1, false)")
	local keys = {}
	for _, line in ipairs(lines) do
		local key, desc = line:match("^%s+(%S+)   (%S.-)%s*$")
		if key then
			keys[#keys + 1] = key .. " " .. desc
		elseif line:find("─", 1, true) then
			keys[#keys + 1] = "---"
		end
	end
	-- Enter keeps the place of the press, which was bound before the rest.
	eq(keys, {
		"Enter restart",
		"x toggle",
		"Ctrl-r refresh",
		"Shift-Tab back",
		"gg ·",
		"---",
		"? show the keys",
		"q close",
	})
end

T["help"]["can be turned off"] = function()
	child.lua(
		[[win = Mochi.window({ width = 20, height = 3, enter = true, keys = { ["?"] = false } })]]
	)
	eq(child.lua_get([[vim.fn.maparg("?", "n", false, true).buffer]]), vim.NIL)
end

T["use_key"] = new_set()

T["use_key"]["a key says what it does now, and the window's own key comes back"] = function()
	child.lua([[
		local m = require("mochi")
		open = m.signal(false)
		win = Mochi.window({ width = 40, height = 8, border = "rounded", enter = true })
		local Dialog = m.component(function()
			m.use_key("q", function() open(false) end, { desc = "cancel" })
			m.use_key("<CR>", function() end, { desc = "restart" })
			return m.block("Restart api?")
		end)
		Mochi.view(win):render(m.block({ "base", m.show(open, Dialog) }))
		function keys()
			require("mochi.reactive").flush()
			local out = {}
			for _, map in ipairs(vim.api.nvim_buf_get_keymap(win.buf, "n")) do
				out[map.lhs] = map.desc or ""
			end
			return out
		end
	]])
	local before =
		{ ["<CR>"] = "press what is under the cursor", ["?"] = "show the keys", q = "close" }
	eq(child.lua_get("keys()"), before)
	child.lua("open(true)")
	eq(child.lua_get("keys()"), { ["<CR>"] = "restart", ["?"] = "show the keys", q = "cancel" })
	child.lua("open(false)")
	eq(child.lua_get("keys()"), before)
	-- and q closes the window again
	child.type_keys("q")
	eq(child.lua_get("win:win_valid() == true"), false)
end

T["size"] = new_set()

--- Where a window is and how big, without its border.
local function geom(expr)
	return child.lua_get(([[(function(win)
		local pos = vim.api.nvim_win_get_position(win)
		return { row = pos[1], col = pos[2], width = vim.api.nvim_win_get_width(win), height = vim.api.nvim_win_get_height(win) }
	end)(%s)]]):format(expr))
end

T["size"]["a float takes cells, fractions of the editor, or all of it"] = function()
	child.lua([[w = Mochi.window({ width = 30, height = 0.5 })]])
	local g = geom("w.win")
	eq({ g.width, g.height }, { 30, 15 })
	-- Centered.
	eq(g.col, 35)
	child.lua([[w:close(); w = Mochi.window({ width = 0, height = 0, border = "none" })]])
	g = geom("w.win")
	eq({ g.width, g.row, g.col }, { 100, 0, 0 })
end

T["size"]["min and max bound what it asks for"] = function()
	child.lua([[w = Mochi.window({ width = 0.9, max_width = 40, height = 2, min_height = 6 })]])
	local g = geom("w.win")
	eq({ g.width, g.height }, { 40, 6 })
end

T["size"]["row and col place a float, from the far side when negative"] = function()
	child.lua([[w = Mochi.window({ width = 10, height = 3, row = 2, col = 5, border = "none" })]])
	local g = geom("w.win")
	eq({ g.row, g.col }, { 2, 5 })
	child.lua(
		[[w:close(); w = Mochi.window({ width = 10, height = 3, row = -1, col = -1, border = "none" })]]
	)
	g = geom("w.win")
	eq(g.row + g.height <= 30, true)
	eq(g.col + g.width, 99)
end

T["size"]["width and height can be functions of the window"] = function()
	child.lua(
		[[w = Mochi.window({ width = function() return 17 end, height = function() return 4 end })]]
	)
	local g = geom("w.win")
	eq({ g.width, g.height }, { 17, 4 })
end

T["size"]["a float follows the editor's size"] = function()
	child.lua([[w = Mochi.window({ width = 0.5, height = 0.5 })]])
	eq(geom("w.win").width, 50)
	child.o.columns = 60
	child.lua([[vim.wait(500, function() return vim.api.nvim_win_get_width(w.win) == 30 end, 10)]])
	eq(geom("w.win").width, 30)
end

T["splits"] = new_set()

T["splits"]["a split goes along the side it names"] = function()
	child.lua([[w = Mochi.window({ position = "right", width = 25 })]])
	local g = geom("w.win")
	eq(g.width, 25)
	eq(g.col + g.width, 100)
	child.lua([[w:close(); w = Mochi.window({ position = "bottom", height = 5 })]])
	g = geom("w.win")
	eq(g.height, 5)
	eq(child.lua_get("vim.api.nvim_win_get_config(w.win).relative"), "")
end

T["splits"]["two splits on one side share it"] = function()
	child.lua([[
		one = Mochi.window({ position = "bottom", height = 8 })
		two = Mochi.window({ position = "bottom", height = 8 })
	]])
	local a, b = geom("one.win"), geom("two.win")
	-- Side by side in the same band at the bottom, each half of it.
	eq(a.row, b.row)
	eq(math.abs(a.width - b.width) <= 1, true)
	eq(a.width + b.width + 1, 100)
end

T["splits"]["another buffer opened in a split goes to the main window"] = function()
	child.lua([[
		main = vim.api.nvim_get_current_win()
		w = Mochi.window({ position = "bottom", height = 5 })
		other = vim.api.nvim_create_buf(true, false)
		-- As the user would, from the split.
		vim.api.nvim_set_current_win(w.win)
		vim.cmd("buffer " .. other)
	]])
	child.lua([[vim.wait(100, function() return false end, 10)]])
	eq(child.lua_get("vim.api.nvim_win_get_buf(w.win) == w.buf"), true)
	eq(child.lua_get("vim.api.nvim_win_get_buf(main) == other"), true)
	eq(child.lua_get("vim.api.nvim_get_current_win() == main"), true)
end

T["splits"]["with fixbuf = false it keeps the buffer opened in it"] = function()
	child.lua([[
		w = Mochi.window({ position = "bottom", height = 5, fixbuf = false })
		other = vim.api.nvim_create_buf(true, false)
		vim.api.nvim_win_set_buf(w.win, other)
		vim.wait(50, function() return false end, 10)
	]])
	eq(child.lua_get("vim.api.nvim_win_get_buf(w.win) == other"), true)
	eq(child.lua_get("w.buf == other"), true)
end

T["buffer"] = new_set()

T["buffer"]["text fills its scratch buffer, from a string, lines or a function"] = function()
	child.lua([[w = Mochi.window({ text = "one\ntwo" })]])
	eq(child.lua_get("vim.api.nvim_buf_get_lines(w.buf, 0, -1, false)"), { "one", "two" })
	eq(child.lua_get("vim.bo[w.buf].filetype"), "mochi_win")
	child.lua(
		[[w:close(); w = Mochi.window({ text = { "a", "b", "c" }, scratch_ft = "markdown" })]]
	)
	eq(child.lua_get("vim.api.nvim_buf_get_lines(w.buf, 0, -1, false)"), { "a", "b", "c" })
	eq(child.lua_get("vim.bo[w.buf].filetype"), "markdown")
	child.lua([[w:close(); w = Mochi.window({ text = function() return { "made" } end })]])
	eq(child.lua_get("vim.api.nvim_buf_get_lines(w.buf, 0, -1, false)"), { "made" })
end

T["buffer"]["a window is for editing until a view draws in it"] = function()
	child.lua([[
		m = require("mochi")
		plain = Mochi.window({ text = "one", enter = true })
		split = Mochi.window({ position = "right", text = "two", enter = true })
		drawn = Mochi.window({ text = "three", enter = true })
		view = Mochi.view(drawn)
		view:render(m.block("x"))
		require("mochi.reactive").flush()
	]])
	eq(
		child.lua_get("{ vim.bo[plain.buf].modifiable, vim.bo[split.buf].modifiable }"),
		{ true, true }
	)
	eq(child.lua_get("vim.bo[drawn.buf].modifiable"), false)
	-- Typing in a plain one changes its text.
	child.lua("vim.api.nvim_set_current_win(plain.win)")
	child.type_keys("A", "!", "<Esc>")
	eq(child.lua_get("vim.api.nvim_buf_get_lines(plain.buf, 0, -1, false)"), { "one!" })
	-- A view gives the buffer back as it found it.
	child.lua("view:destroy()")
	eq(child.lua_get("vim.bo[drawn.buf].modifiable"), true)
	-- bo still decides, either way.
	child.lua([[locked = Mochi.window({ text = "four", bo = { modifiable = false } })]])
	eq(child.lua_get("vim.bo[locked.buf].modifiable"), false)
end

T["buffer"]["a file shows read only"] = function()
	child.lua([[
		path = vim.fn.tempname()
		vim.fn.writefile({ "from the file" }, path)
		w = Mochi.window({ file = path })
	]])
	eq(child.lua_get("vim.api.nvim_buf_get_lines(w.buf, 0, -1, false)"), { "from the file" })
	eq(child.lua_get("{ vim.bo[w.buf].readonly, vim.bo[w.buf].modifiable }"), { true, false })
end

T["buffer"]["a buffer given is shown, and left when it closes"] = function()
	child.lua([[
		mine = vim.api.nvim_create_buf(false, true)
		vim.api.nvim_buf_set_lines(mine, 0, -1, false, { "mine" })
		w = Mochi.window({ buf = mine })
	]])
	eq(child.lua_get("w.buf == mine"), true)
	child.lua("w:close()")
	child.lua([[vim.wait(100, function() return not w:win_valid() end, 10)]])
	eq(child.lua_get("vim.api.nvim_buf_is_valid(mine)"), true)
end

T["buffer"]["options, variables and callbacks are set as it opens"] = function()
	child.lua([[
		calls = {}
		w = Mochi.window({
			bo = { shiftwidth = 7 }, wo = { number = true },
			b = { tag = "buf" }, w = { tag = "win" },
			on_buf = function(self) calls[#calls + 1] = "buf " .. tostring(self.win == nil or not vim.api.nvim_win_is_valid(self.win)) end,
			on_win = function(self) calls[#calls + 1] = "win " .. tostring(vim.api.nvim_win_is_valid(self.win)) end,
			on_close = function() calls[#calls + 1] = "close" end,
		})
	]])
	eq(
		child.lua_get(
			"{ vim.bo[w.buf].shiftwidth, vim.wo[w.win].number, vim.b[w.buf].tag, vim.w[w.win].tag }"
		),
		{ 7, true, "buf", "win" }
	)
	child.lua("w:close()")
	child.lua([[vim.wait(100, function() return #calls == 3 end, 10)]])
	eq(child.lua_get("calls"), { "buf true", "win true", "close" })
end

T["show"] = new_set()

T["show"]["toggle hides and shows it again, with the same buffer"] = function()
	child.lua([[w = Mochi.window({ text = "kept", enter = false }); buf = w.buf]])
	child.lua("w:toggle()")
	eq(child.lua_get("w:valid() == true"), false)
	child.lua("w:toggle()")
	eq(child.lua_get("w:valid() == true"), true)
	eq(child.lua_get("w.buf == buf"), true)
	eq(child.lua_get("vim.api.nvim_buf_get_lines(w.buf, 0, -1, false)"), { "kept" })
end

T["show"]["show = false waits for show(), and enter = false keeps the cursor"] = function()
	child.lua([[before = vim.api.nvim_get_current_win(); w = Mochi.window({ show = false })]])
	eq(child.lua_get("w.win == nil or not vim.api.nvim_win_is_valid(w.win)"), true)
	child.lua([[w:close(); w = Mochi.window({ enter = false })]])
	eq(child.lua_get("vim.api.nvim_get_current_win() == before"), true)
	eq(child.lua_get("w:valid() == true"), true)
end

T["show"]["the last window closes too"] = function()
	child.lua([[
		w = Mochi.window({ position = "current" })
		vim.cmd("only")
		w:close()
		vim.wait(100, function() return false end, 10)
	]])
	eq(child.lua_get("w:win_valid() == true"), false)
	eq(child.lua_get("#vim.api.nvim_list_wins() >= 1"), true)
end

T["keys"] = new_set()

T["keys"]["take a string of keys, a function, an action or a table"] = function()
	child.lua([[
		pressed = {}
		w = Mochi.window({
			keys = {
				a = function() pressed[#pressed + 1] = "fn" end,
				b = { function() pressed[#pressed + 1] = "table" end, desc = "from a table" },
				c = "mine",
				d = { "<cmd>let g:typed = 1<cr>", mode = { "n", "x" } },
				q = false,
			},
			actions = {
				mine = { action = function() pressed[#pressed + 1] = "action" end, desc = "my action" },
			},
		})
	]])
	child.type_keys("a", "b", "c", "d")
	eq(child.lua_get("pressed"), { "fn", "table", "action" })
	eq(child.lua_get("vim.g.typed"), 1)
	eq(child.lua_get("vim.fn.maparg('b', 'n', false, true).desc"), "from a table")
	eq(child.lua_get("vim.fn.maparg('c', 'n', false, true).desc"), "my action")
	eq(child.lua_get("vim.fn.maparg('d', 'x') ~= ''"), true)
	-- q = false leaves q alone.
	eq(child.lua_get("vim.fn.maparg('q', 'n')"), "")
end

T["keys"]["an action that returns keys has them typed"] = function()
	child.lua([[
		w = Mochi.window({
			text = "abc",
			keys = { x = "jump" },
			actions = { jump = function() return "$" end },
		})
		vim.api.nvim_win_set_cursor(w.win, { 1, 0 })
	]])
	child.type_keys("x")
	eq(child.lua_get("vim.api.nvim_win_get_cursor(w.win)[2]"), 2)
end

T["keys"]["q closes it, and a key twice in one mode warns"] = function()
	child.lua([[
		notes = {}
		vim.notify = function(msg, lvl) notes[#notes + 1] = { msg = msg, lvl = lvl } end
		w = Mochi.window({ keys = { ["<c-x>"] = function() end, ["<C-X>"] = function() end } })
	]])
	eq(child.lua_get("#notes"), 1)
	eq(child.lua_get("notes[1].lvl"), vim.log.levels.WARN)
	child.type_keys("q")
	child.lua([[vim.wait(100, function() return not w:win_valid() end, 10)]])
	eq(child.lua_get("w:win_valid() == true"), false)
end

T["events"] = new_set()

T["events"]["on() runs for the buffer and is removed when it returns true"] = function()
	child.lua([[
		seen = 0
		w = Mochi.window({ text = "x" })
		w:on("User", function() seen = seen + 1; return seen == 2 end, { pattern = "MochiTest" })
		for _ = 1, 4 do vim.api.nvim_exec_autocmds("User", { pattern = "MochiTest" }) end
	]])
	eq(child.lua_get("seen"), 2)
end

return T

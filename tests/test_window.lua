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

return T

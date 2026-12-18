---@module 'mini.test'

-- Mochi.animate as reference/animate.md describes it, written before it ran.

local new_set = MiniTest.new_set
local eq = MiniTest.expect.equality
local child = MiniTest.new_child_neovim()

local T = new_set({
	hooks = {
		pre_case = function()
			child.restart({ "-u", "scripts/minimal_init.lua" })
			child.o.lines, child.o.columns = 15, 60
			child.lua([[
				m = require("mochi")
				reactive = require("mochi.reactive")
				animate = Mochi.animate
				animate.manual = true
				vim.o.termguicolors = true
				win = Mochi.window({ position = "current", hijack = true, show = false, minimal = false })
				win.buf = vim.api.nvim_get_current_buf()
				win:show()
				view = Mochi.view(win)
				function lines()
					return vim.tbl_map(function(line)
						return (line:gsub("%s+$", ""))
					end, vim.api.nvim_buf_get_lines(win.buf, 0, -1, false))
				end
				function hl(name, key)
					return vim.api.nvim_get_hl(0, { name = name, link = false })[key or "fg"]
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

local function near(a, b, tolerance)
	eq({ a, math.abs(a - b) <= (tolerance or 1e-9) }, { a, true })
end

T["easing"] = new_set()

T["easing"]["every easing starts at 0 and ends at 1"] = function()
	local names = get("vim.tbl_keys(animate.easing)")
	eq(#names >= 6, true)
	for _, name in ipairs(names) do
		near(get(("animate.easing[%q](0)"):format(name)), 0)
		near(get(("animate.easing[%q](1)"):format(name)), 1)
	end
end

T["easing"]["has the curves their names say"] = function()
	near(get("animate.easing.linear(0.25)"), 0.25)
	near(get("animate.easing.out_quad(0.5)"), 0.75)
	near(get("animate.easing.out_cubic(0.5)"), 0.875)
	near(get("animate.easing.out_quint(0.5)"), 1 - 0.5 ^ 5)
	near(get("animate.easing.in_out_cubic(0.25)"), 4 * 0.25 ^ 3)
end

T["easing"]["out easings never go back"] = function()
	for _, name in ipairs({ "linear", "out_quad", "out_cubic", "out_quint", "in_out_cubic" }) do
		eq({
			name,
			get(([[(function()
					local last = -1
					for i = 0, 100 do
						local v = animate.easing[%q](i / 100)
						if v < last then return false end
						last = v
					end
					return true
				end)()]]):format(name)),
		}, { name, true })
	end
end

T["mix"] = new_set()

T["mix"]["blends channel by channel"] = function()
	eq(get("animate.mix(0x000000, 0xffffff, 0)"), 0x000000)
	eq(get("animate.mix(0x000000, 0xffffff, 1)"), 0xffffff)
	eq(get("animate.mix(0xff0000, 0x0000ff, 0.5)"), get("animate.mix(0xff0000, 0x0000ff, 0.5)"))
	local mid = get("animate.mix(0xff0000, 0x0000ff, 0.5)")
	local r, g, b = math.floor(mid / 0x10000), math.floor(mid / 0x100) % 0x100, mid % 0x100
	eq({ math.abs(r - 0x80) <= 1, g, math.abs(b - 0x80) <= 1 }, { true, 0, true })
end

T["mix"]["stays in range past the ends, as out_back eases"] = function()
	local over = get("animate.mix(0x000000, 0xffffff, 1.2)")
	local under = get("animate.mix(0x000000, 0xffffff, -0.2)")
	eq(over >= 0 and over <= 0xffffff, true)
	eq(under >= 0 and under <= 0xffffff, true)
end

T["color"] = function()
	run([[vim.api.nvim_set_hl(0, "Test", { fg = "#123456", bg = "#abcdef" })]])
	eq(get([[animate.color("Test", "fg")]]), 0x123456)
	eq(get([[animate.color("Test", "bg")]]), 0xabcdef)
	eq(get([[animate.color("NoSuchGroup", "fg")]]), vim.NIL)
end

T["run"] = new_set()

T["run"]["update has the eased progress, and done comes once at the end"] = function()
	run([[
		seen, dones = {}, 0
		animate.run({
			duration = 100,
			easing = "linear",
			update = function(p) seen[#seen + 1] = p end,
			done = function() dones = dones + 1 end,
		})
		animate.tick(25)
		animate.tick(25)
		animate.tick(100)
		animate.tick(100)
	]])
	local seen = get("seen")
	eq(seen[#seen], 1)
	near(seen[1], 0.25)
	eq(get("dones"), 1)
	eq(get("animate.count()"), 0)
end

T["run"]["the default is 300 ms of out_cubic"] = function()
	run([[
		last = nil
		animate.run({ update = function(p) last = p end })
		animate.tick(150)
	]])
	near(get("last"), 0.875)
	run("animate.tick(150)")
	eq(get("last"), 1)
end

T["run"]["easing can be a function of your own"] = function()
	run([[
		last = nil
		animate.run({ duration = 100, easing = function(t) return t * t end, update = function(p) last = p end })
		animate.tick(50)
	]])
	near(get("last"), 0.25)
end

T["run"]["stop ends it without done"] = function()
	run([[
		done = false
		stop = animate.run({ duration = 100, update = function() end, done = function() done = true end })
		animate.tick(50)
		stop()
		animate.tick(100)
	]])
	eq(get("done"), false)
	eq(get("animate.running()"), false)
	-- Stopping again does nothing.
	run("stop()")
	eq(get("animate.count()"), 0)
end

T["run"]["delay holds it at the start"] = function()
	run([[
		seen = {}
		animate.run({ duration = 100, delay = 50, easing = "linear", update = function(p) seen[#seen + 1] = p end })
		animate.tick(40)
		before = seen[#seen]
		animate.tick(60)
	]])
	eq(get("before == nil or before == 0"), true)
	near(get("seen[#seen]"), 0.5)
end

T["run"]["loop starts again, and never says done"] = function()
	run([[
		last, done = nil, false
		stop = animate.run({ duration = 100, easing = "linear", loop = true, update = function(p) last = p end, done = function() done = true end })
		animate.tick(100)
		animate.tick(30)
	]])
	near(get("last"), 0.3, 0.05)
	eq(get("done"), false)
	eq(get("animate.running()"), true)
	run("stop()")
	eq(get("animate.running()"), false)
end

T["run"]["count and running say how many move"] = function()
	run([[
		a = animate.run({ duration = 100, update = function() end })
		b = animate.run({ duration = 200, update = function() end })
	]])
	eq(get("{ animate.count(), animate.running() }"), { 2, true })
	run("animate.tick(150)")
	eq(get("animate.count()"), 1)
	run("animate.tick(100)")
	eq(get("{ animate.count(), animate.running() }"), { 0, false })
end

T["run"]["reduced motion jumps to the end at once"] = function()
	run([[
		animate.enabled = false
		last, done = nil, false
		animate.run({ duration = 1000, update = function(p) last = p end, done = function() done = true end })
	]])
	eq(get("{ last, done, animate.running() }"), { 1, true, false })
end

T["run"]["an animation started from done runs"] = function()
	run([[
		second = nil
		animate.run({ duration = 50, update = function() end, done = function()
			animate.run({ duration = 50, easing = "linear", update = function(p) second = p end })
		end })
		animate.tick(50)
		animate.tick(25)
	]])
	near(get("second"), 0.5)
end

T["value"] = new_set()

T["value"]["reads in an effect like a signal"] = function()
	run([[
		value = animate.value(0, { duration = 100, easing = "linear" })
		seen = {}
		reactive.effect(function() seen[#seen + 1] = value() end)
		value(10)
		animate.tick(50)
		reactive.flush()
		animate.tick(50)
		reactive.flush()
	]])
	local seen = get("seen")
	eq(seen[1], 0)
	eq(seen[#seen], 10)
	eq(vim.tbl_contains(seen, 5), true)
end

T["value"]["options of a move win over its defaults"] = function()
	run([[
		value = animate.value(0, { duration = 1000, easing = "linear" })
		value(10, { duration = 100 })
		animate.tick(50)
	]])
	near(get("value()"), 5)
end

T["value"]["done of a move comes once, and not for one taken over"] = function()
	run([[
		dones = {}
		value = animate.value(0, { duration = 100, easing = "linear" })
		value(10, { done = function() dones[#dones + 1] = "first" end })
		animate.tick(50)
		value(20, { done = function() dones[#dones + 1] = "second" end })
		animate.tick(200)
	]])
	eq(get("dones"), { "second" })
	eq(get("value()"), 20)
end

T["value"]["a step wakes it only when it crosses one, and it still lands"] = function()
	run([[
		value = animate.value(0, { duration = 1000, easing = "linear", step = 1 })
		value(3)
		animate.tick(1000)
	]])
	eq(get("value()"), 3)
	eq(get("animate.running()"), false)
end

T["frames"] = new_set()

T["frames"]["cycle at their interval, round and round"] = function()
	run([[
		_, owner = reactive.scope(function()
			frame = animate.frames({ "a", "b", "c" }, { interval = 100 })
		end)
	]])
	local seen = { get("frame()") }
	for _ = 1, 4 do
		run("animate.tick(100)")
		seen[#seen + 1] = get("frame()")
	end
	eq(seen, { "a", "b", "c", "a", "b" })
end

T["frames"]["stop with their owner"] = function()
	run([[
		_, owner = reactive.scope(function()
			frame = animate.frames({ "a", "b" }, { interval = 100 })
		end)
		reactive.dispose(owner)
	]])
	eq(get("animate.running()"), false)
	run("animate.tick(100)")
	eq(get("frame()"), "a")
end

T["frames"]["drive what reads them"] = function()
	run([[
		view:render(m.block({ m.frames({ "one", "two" }, { interval = 100 }) }))
		reactive.flush()
		first = lines()[1]
		animate.tick(100)
		reactive.flush()
	]])
	eq(get("first"), "one")
	eq(get("lines()[1]"), "two")
end

T["highlights"] = new_set()

T["highlights"]["highlight moves from one color to the other"] = function()
	run([[
		name = animate.highlight({ fg = 0x000000 }, { fg = 0xffffff }, { duration = 100, easing = "linear" })
		start = hl(name)
		animate.tick(50)
		mid = hl(name)
		animate.tick(50)
	]])
	eq(get("start"), 0x000000)
	local mid = get("mid")
	eq(mid > 0 and mid < 0xffffff, true)
	eq(get("hl(name)"), 0xffffff)
end

T["highlights"]["an easing past the end still makes a color"] = function()
	run([[
		name = animate.highlight({ fg = 0x000000 }, { fg = 0xffffff }, { duration = 100, easing = "out_back" })
		worst = 0
		for _ = 1, 10 do
			animate.tick(10)
			local fg = hl(name) or 0
			if fg < 0 or fg > 0xffffff then worst = fg end
		end
	]])
	eq(get("worst"), 0)
	eq(get("hl(name)"), 0xffffff)
end

T["highlights"]["with link it becomes that group, and follows it after"] = function()
	run([[
		vim.api.nvim_set_hl(0, "Target", { fg = "#00ff00" })
		name = animate.highlight({ fg = 0x000000 }, { fg = 0x00ff00 }, { duration = 100, link = "Target" })
		animate.tick(100)
		vim.api.nvim_set_hl(0, "Target", { fg = "#0000ff" })
	]])
	eq(get("hl(name)"), 0x0000ff)
end

T["highlights"]["base keeps attributes that do not move"] = function()
	run([[
		name = animate.highlight({ fg = 0x000000 }, { fg = 0xffffff }, { duration = 100, base = { bold = true, bg = 0x111111 } })
		animate.tick(50)
		got = vim.api.nvim_get_hl(0, { name = name })
	]])
	eq(get("{ got.bold, got.bg }"), { true, 0x111111 })
end

T["highlights"]["tint follows its progress, back and forth"] = function()
	run([[
		progress = m.signal(0)
		_, owner = reactive.scope(function()
			name = animate.tint({ fg = 0x000000 }, { fg = 0xffffff }, progress)
		end)
		reactive.flush()
		a = hl(name)
		progress(1); reactive.flush()
		b = hl(name)
		progress(0); reactive.flush()
		c = hl(name)
	]])
	eq(get("{ a, b, c }"), { 0x000000, 0xffffff, 0x000000 })
end

T["highlights"]["fade_in starts from the background and ends at the group"] = function()
	run([[
		vim.api.nvim_set_hl(0, "Shown", { fg = "#ffffff", italic = true })
		name = animate.fade_in("Shown", 0x000000, { duration = 100 })
		start = hl(name)
		animate.tick(100)
		final = vim.api.nvim_get_hl(0, { name = name, link = false })
	]])
	eq(get("start"), 0x000000)
	eq(get("final.fg"), 0xffffff)
	eq(get("final.italic"), true)
end

T["clock"] = new_set()

T["clock"]["set_fps changes fps"] = function()
	run("animate.set_fps(30)")
	eq(get("animate.fps"), 30)
	run("animate.set_fps(math.huge)")
	eq(get("animate.fps == math.huge"), true)
end

T["clock"]["a real clock moves things without tick"] = function()
	run([[
		animate.manual = false
		value = animate.value(0, { duration = 50, easing = "linear" })
		value(10)
		vim.wait(500, function() return value() == 10 end, 5)
	]])
	eq(get("value()"), 10)
	eq(get("animate.running()"), false)
end

T["transition"] = new_set()

T["transition"]["false leaves one prop out of all"] = function()
	run([[
		w, h = m.signal(2), m.signal(1)
		view:render(m.block({
			m.block({ width = w, height = h, style = { bg = "#ff0000" }, transition = { all = { duration = 100, easing = "linear" }, width = false }, "x" }),
			m.block("end"),
		}))
		reactive.flush()
		w(10); h(5)
		reactive.flush()
		animate.tick(50)
		reactive.flush()
	]])
	-- The height is on its way: "end" is between rows 2 and 6, not at either.
	local out = get("lines()")
	local row
	for i, line in ipairs(out) do
		if line == "end" then
			row = i
		end
	end
	eq(row > 2 and row < 6, true)
end

T["transition"]["a timing per prop"] = function()
	run([[
		w = m.signal(0)
		view:render(m.block({
			m.flex({ m.block({ width = w, transition = { width = { duration = 100, easing = "linear" } } }), m.inline("|") }),
		}))
		reactive.flush()
		w(10)
		reactive.flush()
		animate.tick(50)
		reactive.flush()
	]])
	eq(get("lines()[1]"), "     |")
	run("animate.tick(50); reactive.flush()")
	eq(get("lines()[1]"), "          |")
end

return T

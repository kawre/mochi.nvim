---@module 'mini.test'

local new_set = MiniTest.new_set
local eq = MiniTest.expect.equality
local child = MiniTest.new_child_neovim()

local T = new_set({
	hooks = {
		pre_case = function()
			child.restart({ "-u", "scripts/minimal_init.lua" })
			child.lua([[
				require("mochi")
				cmd = require("mochi.cmd")
				ran = {}
				notes = {}
				vim.notify = function(msg, lvl) notes[#notes + 1] = { msg = msg, lvl = lvl } end
				-- Commands of a test's own, with options, a hidden one and a private one.
				cmd.commands = {
					open = {
						function(options) ran[#ran + 1] = { "open", options } end,
						_args = { mode = { "fast", "slow", "safe" }, size = { "big", "small" } },
					},
					tools = {
						function() ran[#ran + 1] = { "tools" } end,
						build = { function() ran[#ran + 1] = { "build" } end },
						bench = { function() ran[#ran + 1] = { "bench" } end },
						secret = { function() end, _private = true },
					},
				}
				function complete(line)
					local list = cmd.complete(nil, line)
					table.sort(list)
					return list
				end
			]])
		end,
		post_once = function()
			child.stop()
		end,
	},
})

T["parse"] = new_set()

T["parse"]["splits on spaces, with an empty last part after a trailing space"] = function()
	eq(child.lua_get([[{ cmd.parse("open mode=fast") }]]), { { "open", "mode=fast" }, { "mode" } })
	eq(child.lua_get([[{ cmd.parse("  tools   build ") }]])[1], { "tools", "build", "" })
	eq(child.lua_get([[{ cmd.parse("a=1 b=2 c") }]])[2], { "a", "b" })
end

T["complete"] = new_set()

T["complete"]["lists the commands, but not private or underscored ones"] = function()
	eq(child.lua_get([[complete("Mochi ")]]), { "open", "tools" })
	eq(child.lua_get([[complete("Mochi to")]]), { "tools" })
	eq(child.lua_get([[complete("Mochi tools ")]]), { "bench", "build" })
	eq(child.lua_get([[complete("Mochi tools b")]]), { "bench", "build" })
	eq(child.lua_get([[complete("Mochi tools bu")]]), { "build" })
	eq(child.lua_get([[complete("Mochi nothing ")]]), {})
end

T["complete"]["offers the options of a command, and each only once"] = function()
	eq(child.lua_get([[complete("Mochi open ")]]), { "mode=", "size=" })
	eq(child.lua_get([[complete("Mochi open mode=fast ")]]), { "size=" })
	eq(child.lua_get([[complete("Mochi open s")]]), { "size=" })
end

T["complete"]["offers the values of an option, leaving out those given"] = function()
	eq(child.lua_get([[complete("Mochi open mode=")]]), { "fast", "safe", "slow" })
	eq(child.lua_get([[complete("Mochi open mode=s")]]), { "safe", "slow" })
	eq(child.lua_get([[complete("Mochi open mode=slow,")]]), { "fast", "safe" })
	eq(child.lua_get([[complete("Mochi open mode=slow,sa")]]), { "safe" })
	eq(child.lua_get([[complete("Mochi open size=big mode=f")]]), { "fast" })
end

T["complete"]["with nothing to complete, offers nothing"] = function()
	eq(child.lua_get([[cmd.rec_complete({}, {}, cmd.commands)]]), {})
	eq(child.lua_get([[cmd.rec_complete({ "x" }, {}, nil)]]), {})
end

T["exec"] = new_set()

T["exec"]["runs the command named, however deep"] = function()
	child.lua([[
		cmd.exec({ name = "Mochi", args = "tools" })
		cmd.exec({ name = "Mochi", args = "tools build" })
		cmd.exec({ name = "Mochi", args = "TOOLS   BENCH" })
	]])
	eq(child.lua_get("ran"), { { "tools" }, { "build" }, { "bench" } })
	eq(child.lua_get("notes"), {})
end

T["exec"]["passes the options, split on commas"] = function()
	child.lua([[cmd.exec({ name = "Mochi", args = "open mode=fast,safe size=big" })]])
	eq(child.lua_get("ran"), { { "open", { mode = { "fast", "safe" }, size = { "big" } } } })
end

T["exec"]["an unknown command says so and runs nothing"] = function()
	child.lua([[
		cmd.exec({ name = "Mochi", args = "nothing" })
		cmd.exec({ name = "Mochi", args = "tools nothing" })
		cmd.exec({ name = "Mochi", args = "" })
	]])
	eq(child.lua_get("ran"), {})
	eq(child.lua_get("#notes"), 3)
	eq(child.lua_get("notes[1].lvl"), vim.log.levels.ERROR)
	eq(child.lua_get("notes[1].msg"):find("Invalid command: `Mochi nothing`", 1, true) ~= nil, true)
end

T["exec"]["the :Mochi command completes and runs through it"] = function()
	child.lua([[vim.cmd("Mochi tools build")]])
	eq(child.lua_get("ran"), { { "build" } })
	local list = child.lua_get([[vim.fn.getcompletion("Mochi tools b", "cmdline")]])
	table.sort(list)
	eq(list, { "bench", "build" })
end

return T

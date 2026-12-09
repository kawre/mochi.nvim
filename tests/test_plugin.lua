---@module 'mini.test'

local new_set = MiniTest.new_set
local eq = MiniTest.expect.equality
local child = MiniTest.new_child_neovim()

local T = new_set({
	hooks = {
		post_once = child.stop,
	},
})

local function start(args)
	child.restart(vim.list_extend({ "-u", "scripts/minimal_init.lua" }, args or {}))
end

T["Mochi is there at startup, and mochi is not loaded until it is used"] = function()
	start()
	eq(child.lua_get([[type(Mochi)]]), "table")
	eq(child.lua_get([[package.loaded["mochi"] == nil]]), true)
	eq(child.lua_get([[package.loaded["mochi.window"] == nil]]), true)

	child.lua([[win = Mochi.window({ position = "float", width = 20, height = 3 })]])
	eq(child.lua_get([[package.loaded["mochi.window"] ~= nil]]), true)
	eq(child.lua_get([[vim.api.nvim_win_is_valid(win.win)]]), true)
end

T["require('mochi') keeps the Mochi of startup"] = function()
	start()
	child.lua([[before = Mochi; m = require("mochi")]])
	eq(child.lua_get([[rawequal(before, Mochi)]]), true)
	eq(child.lua_get([[type(m.block)]]), "function")
end

T["a Mochi set before the plugin loads is left alone"] = function()
	start({ "--cmd", "lua Mochi = { mine = true }" })
	eq(child.lua_get([[Mochi.mine]]), true)
end

T["--noplugin: require('mochi') still sets Mochi"] = function()
	start({ "--noplugin" })
	eq(child.lua_get([[Mochi == nil]]), true)
	child.lua([[require("mochi")]])
	eq(child.lua_get([[type(Mochi.views)]]), "table")
end

T[":Mochi is there without setup(), and loads mochi.cmd on first use"] = function()
	start()
	eq(child.fn.exists(":Mochi"), 2)
	eq(child.lua_get([[package.loaded["mochi"] == nil]]), true)
	eq(child.lua_get([[package.loaded["mochi.cmd"] == nil]]), true)
	eq(child.fn.getcompletion("Mochi ins", "cmdline"), { "inspect" })
	eq(child.lua_get([[package.loaded["mochi.cmd"] ~= nil]]), true)
	child.lua([[called = false; Mochi.devkit.inspect = function() called = true end]])
	child.cmd("Mochi inspect")
	eq(child.lua_get([[called]]), true)
end

return T

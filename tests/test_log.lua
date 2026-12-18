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
				notes = {}
				vim.notify = function(msg, lvl) notes[#notes + 1] = { msg = msg, lvl = lvl } end
			]])
		end,
		post_once = function()
			child.stop()
		end,
	},
})

T["calling it tells the user, at the info level"] = function()
	child.lua([[Mochi.log("hello", "there")]])
	eq(child.lua_get("notes"), { { msg = "hello there", lvl = vim.log.levels.INFO } })
end

T["debug stays quiet unless debugging"] = function()
	child.lua([[
		Mochi.config.debug = false
		Mochi.log.debug("hidden")
		Mochi.config.debug = true
		Mochi.log.debug("shown")
	]])
	eq(child.lua_get("#notes"), 1)
	eq(child.lua_get("notes[1].msg"), "shown")
end

T["inspect logs inspected values at the info level"] = function()
	child.lua([[Mochi.log.inspect({ a = 1 })]])
	eq(child.lua_get("#notes"), 1)
	eq(child.lua_get("notes[1].lvl"), vim.log.levels.INFO)
	eq(child.lua_get("notes[1].msg"):find("a = 1", 1, true) ~= nil, true)
end

T["logging = false silences notifications"] = function()
	child.lua([[
		Mochi.config.user.logging = false
		Mochi.log("silenced")
		Mochi.log.warn("also silenced")
	]])
	eq(child.lua_get("#notes"), 0)
end

T["an unknown level is an error that names it"] = function()
	child.lua([[Mochi.log.loud("hello")]])
	eq(child.lua_get("#notes"), 1)
	eq(child.lua_get("notes[1].lvl"), vim.log.levels.ERROR)
	eq(child.lua_get("notes[1].msg"), "Invalid log level: loud")
end

T["levels are named in any case"] = function()
	child.lua([[
		Mochi.log.WARN("upper")
		Mochi.log.Error("mixed")
	]])
	eq(child.lua_get("vim.tbl_map(function(n) return n.lvl end, notes)"), {
		vim.log.levels.WARN,
		vim.log.levels.ERROR,
	})
end

T["a message from a fast event waits for the main loop"] = function()
	child.lua([[
		local timer = vim.uv.new_timer()
		timer:start(0, 0, function()
			Mochi.log.warn("from a timer")
			timer:close()
		end)
		vim.wait(500, function() return #notes > 0 end, 5)
	]])
	eq(child.lua_get("notes"), { { msg = "from a timer", lvl = vim.log.levels.WARN } })
end

T["the notification is titled and shown as markdown"] = function()
	child.lua([[
		vim.notify = function(msg, lvl, opts)
			local buf = vim.api.nvim_create_buf(false, true)
			local win = vim.api.nvim_open_win(buf, false, { relative = "editor", row = 0, col = 0, width = 10, height = 1 })
			opts.on_open(win)
			shown = { title = opts.title, ft = vim.bo[buf].filetype, spell = vim.wo[win].spell }
		end
		Mochi.log.info("**bold**")
	]])
	eq(child.lua_get("shown"), { title = "mochi.nvim", ft = "markdown", spell = false })
end

return T

---@module 'mini.test'

-- Mochi.util, case by case as its comments describe it. Written before it ran.

local new_set = MiniTest.new_set
local eq = MiniTest.expect.equality
local child = MiniTest.new_child_neovim()

local T = new_set({
	hooks = {
		pre_case = function()
			child.restart({ "-u", "scripts/minimal_init.lua" })
			child.lua([[
				require("mochi")
				util = Mochi.util
				vim.o.termguicolors = true
			]])
		end,
		post_once = function()
			child.stop()
		end,
	},
})

local function get(expr)
	return child.lua_get(expr)
end

T["normkey"] = new_set()

T["normkey"]["spells a key one way, whatever case it was written in"] = function()
	local cases = {
		["<c-x>"] = "<C-X>",
		["<C-x>"] = "<C-X>",
		["<C-X>"] = "<C-X>",
		["<a-k>"] = "<M-k>",
		["<m-k>"] = "<M-k>",
		["<s-a>"] = "A",
		["<cr>"] = "<CR>",
		["<CR>"] = "<CR>",
		["<esc>"] = "<Esc>",
		["<tab>"] = "<Tab>",
		["<s-tab>"] = "<S-Tab>",
		["<c-space>"] = "<C-Space>",
		["gg"] = "gg",
		["<c-w>j"] = "<C-W>j",
	}
	for key, want in pairs(cases) do
		eq({ key, get(("util.normkey(%q)"):format(key)) }, { key, want })
	end
end

T["normkey"]["leader and localleader are the keys they are set to"] = function()
	-- With none set, the leader is a backslash, spelled as keytrans() does.
	-- keytrans() spells it `\` before Neovim 0.13 and `<Bslash>` after.
	eq(get([[util.normkey("<leader>f")]]), get([[vim.fn.keytrans("\\") .. "f"]]))
	eq(get([[util.normkey("\\f")]]), get([[util.normkey("<leader>f")]]))
	child.lua([[vim.g.mapleader = " "; vim.g.maplocalleader = ","]])
	eq(get([[util.normkey("<Leader>f")]]), "<Space>f")
	eq(get([[util.normkey("<localleader>x")]]), ",x")
end

T["blend"] = new_set()

T["blend"]["alpha of fg over bg"] = function()
	eq(get([[util.blend("#ffffff", "#000000", 0)]]), "#000000")
	eq(get([[util.blend("#ffffff", "#000000", 1)]]), "#ffffff")
	eq(get([[util.blend("#ffffff", "#000000", 0.5)]]), "#808080")
	eq(get([[util.blend("#ff0000", "#0000ff", 0.25)]]), "#4000bf")
	eq(get([[util.blend("#FFAA00", "#000000", 1)]]), "#ffaa00")
end

T["color"] = new_set()

T["color"]["is the first group with the color, through links, or nil"] = function()
	child.lua([[
		vim.api.nvim_set_hl(0, "A", { bg = "#010203" })
		vim.api.nvim_set_hl(0, "B", { fg = "#0a0b0c" })
		vim.api.nvim_set_hl(0, "Linked", { link = "B" })
	]])
	eq(get([[util.color("B")]]), "#0a0b0c")
	eq(get([[util.color({ "A", "B" })]]), "#0a0b0c")
	eq(get([[util.color({ "A", "B" }, "bg")]]), "#010203")
	eq(get([[util.color("Linked")]]), "#0a0b0c")
	eq(get([[util.color("Missing")]]), vim.NIL)
	eq(get([[util.color("A")]]), vim.NIL)
end

T["throttle"] = new_set()

T["throttle"]["runs at once, then once more for what was asked meanwhile"] = function()
	child.lua([[
		calls = 0
		throttled = util.throttle(function() calls = calls + 1 end, 50)
		throttled(); throttled(); throttled()
		first = calls
		vim.wait(200, function() return false end, 10)
	]])
	eq(get("first"), 1)
	eq(get("calls"), 2)
end

T["throttle"]["cancel drops what is waiting"] = function()
	child.lua([[
		calls = 0
		throttled, cancel = util.throttle(function() calls = calls + 1 end, 50)
		throttled(); throttled()
		cancel()
		vim.wait(200, function() return false end, 10)
	]])
	eq(get("calls"), 1)
end

T["throttle"]["after a quiet while it runs at once again"] = function()
	child.lua([[
		calls = 0
		throttled = util.throttle(function() calls = calls + 1 end, 30)
		throttled()
		vim.wait(150, function() return false end, 10)
		throttled()
	]])
	eq(get("calls"), 2)
end

T["icons"] = new_set()

T["icons"]["a fallback without a Nerd Font, the icon with one"] = function()
	child.lua([[Mochi.config.user.nerd_font = true]])
	eq(get([[util.icon(0xf126, "b")]]), vim.fn.nr2char(0xf126))
	eq(get([[util.icon("X", "b")]]), "X")
	child.lua([[Mochi.config.user.nerd_font = false]])
	eq(get([[util.icon(0xf126, "b")]]), "b")
	eq(get([[util.icon(0xf126)]]), "*")
end

T["icons"]["nerd_font comes from setup, then have_nerd_font, then yes"] = function()
	child.lua([[Mochi.config.user.nerd_font = nil; vim.g.have_nerd_font = nil]])
	eq(get("util.nerd_font()"), true)
	child.lua([[vim.g.have_nerd_font = 0]])
	eq(get("util.nerd_font()"), false)
	child.lua([[vim.g.have_nerd_font = 1]])
	eq(get("util.nerd_font()"), true)
	child.lua([[Mochi.config.user.nerd_font = false]])
	eq(get("util.nerd_font()"), false)
end

T["palette"] = new_set()

T["palette"]["mixes shades from the window's colors"] = function()
	child.lua([[
		vim.api.nvim_set_hl(0, "Normal", { fg = "#ffffff", bg = "#000000" })
		vim.api.nvim_set_hl(0, "NormalFloat", {})
		vim.api.nvim_set_hl(0, "Function", { fg = "#00ff00" })
		p = util.palette()
	]])
	eq(get("p.base"), "#000000")
	eq(get("p.text"), "#ffffff")
	eq(get("p.muted"), get([[util.blend("#ffffff", "#000000", 0.6)]]))
	eq(get("p.raised"), get([[util.blend("#ffffff", "#000000", 0.12)]]))
	eq(get("p.accent"), "#00ff00")
	child.lua(
		[[vim.api.nvim_set_hl(0, "Mine", { fg = "#123456" }); p = util.palette({ accent = { "Nope", "Mine" } })]]
	)
	eq(get("p.accent"), "#123456")
end

T["palette"]["a colorscheme with no background gets one by background"] = function()
	child.lua([[
		-- Setting background loads the default colors again: clear them after.
		local function bare(background)
			vim.o.background = background
			vim.api.nvim_set_hl(0, "Normal", {})
			vim.api.nvim_set_hl(0, "NormalFloat", {})
			return util.palette().base
		end
		dark = bare("dark")
		light = bare("light")
	]])
	eq(get("dark"), "#1e1e2e")
	eq(get("light"), "#eff1f5")
end

T["set_hl"] = new_set()

T["set_hl"]["sets groups with a prefix, a link from a string"] = function()
	child.lua([[util.set_hl({ One = { fg = "#123456" }, Two = "One" }, { prefix = "Test" })]])
	eq(get([[vim.api.nvim_get_hl(0, { name = "TestOne" }).fg]]), 0x123456)
	eq(get([[vim.api.nvim_get_hl(0, { name = "TestTwo" }).link]]), "One")
end

T["set_hl"]["managed groups come back after a colorscheme clears them"] = function()
	child.lua([[
		util.set_hl({ Kept = { fg = "#123456" } }, { prefix = "Test" })
		util.set_hl({ Loose = { fg = "#654321" } }, { prefix = "Test", managed = false })
		vim.cmd("hi clear")
		vim.api.nvim_exec_autocmds("ColorScheme", {})
	]])
	eq(get([[vim.api.nvim_get_hl(0, { name = "TestKept" }).fg]]), 0x123456)
	eq(get([[vim.api.nvim_get_hl(0, { name = "TestLoose" }).fg]]), vim.NIL)
end

T["set_hl"]["default leaves a group the user set"] = function()
	child.lua([[
		vim.api.nvim_set_hl(0, "TestMine", { fg = "#111111" })
		util.set_hl({ Mine = { fg = "#222222" } }, { prefix = "Test", default = true })
	]])
	eq(get([[vim.api.nvim_get_hl(0, { name = "TestMine" }).fg]]), 0x111111)
end

return T

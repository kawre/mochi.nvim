---@module 'mini.test'

-- m.input as its reference describes it, written before it ran.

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
				handles = {}
				calls = { change = {}, submit = {}, cancel = {}, focus = 0, blur = 0 }
				function input(name, props)
					props = props or {}
					props.ref = function(h) handles[name] = h end
					props.on_change = props.on_change or function(v) calls.change[#calls.change + 1] = v end
					props.on_submit = props.on_submit or function(v) calls.submit[#calls.submit + 1] = v end
					props.on_cancel = props.on_cancel or function(v) calls.cancel[#calls.cancel + 1] = v end
					props.on_focus = function() calls.focus = calls.focus + 1 end
					props.on_blur = function() calls.blur = calls.blur + 1 end
					props.width = props.width or 20
					return m.input(props)
				end
				function render(el) view:render(el); reactive.flush() end
				function lines()
					return vim.tbl_map(function(line)
						return (line:gsub("%s+$", ""))
					end, vim.api.nvim_buf_get_lines(win.buf, 0, -1, false))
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

local function get(expr)
	return child.lua_get(expr)
end

local function keys(...)
	child.type_keys(...)
	child.lua("reactive.flush()")
end

T["handle"] = new_set()

T["handle"]["reads and sets the value, and the signal follows"] = function()
	run([[val = m.signal("start"); render(m.block({ input("a", { value = val }) }))]])
	eq(get("handles.a.value()"), "start")
	run([[handles.a.value("set"); reactive.flush()]])
	eq(get("val()"), "set")
	eq(get("lines()[1]"), "set")
end

T["handle"]["focus, is_focused, cursor and set_cursor"] = function()
	run([[render(m.block({ input("a", { value = "abcdef" }) }))]])
	eq(get("handles.a.is_focused()"), false)
	run([[handles.a.focus({ insert = false, cursor = 2 }); reactive.flush()]])
	eq(get("handles.a.is_focused()"), true)
	eq(get("handles.a.cursor()"), 2)
	eq(get("vim.fn.mode()"), "n")
	run([[handles.a.set_cursor(4)]])
	eq(get("handles.a.cursor()"), 4)
	keys("x")
	eq(get("handles.a.value()"), "abcdf")
	run([[handles.a.blur(); reactive.flush()]])
	eq(get("handles.a.is_focused()"), false)
	eq(get("{ calls.focus, calls.blur }"), { 1, 1 })
end

T["handle"]["focus puts the cursor in Insert mode by default"] = function()
	run([[render(m.block({ input("a", { value = "ab" }) })); handles.a.focus(); reactive.flush()]])
	eq(get("vim.fn.mode()"), "i")
	keys("c")
	eq(get("handles.a.value()"), "abc")
end

T["handle"]["focus and blur in one go leave Normal mode"] = function()
	run(
		[[render(m.block({ input("a", { value = "ab" }) })); handles.a.focus(); handles.a.blur(); reactive.flush()]]
	)
	child.lua("vim.wait(20, function() return false end)")
	eq(get("vim.fn.mode()"), "n")
	eq(get("handles.a.is_focused()"), false)
end

T["events"] = new_set()

T["events"]["on_change has the text after each edit"] = function()
	run([[render(m.block({ input("a") })); handles.a.focus(); reactive.flush()]])
	keys("a", "b", "c", "<BS>")
	eq(get("calls.change"), { "a", "ab", "abc", "ab" })
end

T["events"]["on_submit on enter has the text, and the input keeps it"] = function()
	run([[render(m.block({ input("a", { value = "x" }) })); handles.a.focus(); reactive.flush()]])
	keys("y", "<CR>")
	eq(get("calls.submit"), { "xy" })
	eq(get("handles.a.value()"), "xy")
end

T["events"]["on_cancel on C-c, and on the second Esc, then it lets go"] = function()
	run([[render(m.block({ input("a", { value = "v" }) })); handles.a.focus(); reactive.flush()]])
	keys("<C-c>")
	eq(get("calls.cancel"), { "v" })
	eq(get("handles.a.is_focused()"), false)
	run([[handles.a.focus(); reactive.flush()]])
	keys("<Esc>")
	eq(get("handles.a.is_focused()"), true)
	keys("<Esc>")
	eq(get("calls.cancel"), { "v", "v" })
	eq(get("handles.a.is_focused()"), false)
end

T["events"]["esc = blur lets go on the first Esc"] = function()
	run(
		[[render(m.block({ input("a", { value = "v", esc = "blur" }) })); handles.a.focus(); reactive.flush()]]
	)
	keys("<Esc>")
	eq(get("handles.a.is_focused()"), false)
	eq(get("vim.fn.mode()"), "n")
end

T["limits"] = new_set()

T["limits"]["max_length takes no more, typed or pasted"] = function()
	run(
		[[render(m.block({ input("a", { max_length = 3 }) })); handles.a.focus(); reactive.flush()]]
	)
	keys("a", "b", "c", "d", "e")
	eq(get("handles.a.value()"), "abc")
	run([[vim.fn.setreg("z", "123456")]])
	keys("<Esc>", "0", "\"zP")
	eq(vim.fn.strchars(get("handles.a.value()")), 3)
end

T["limits"]["max_length counts characters, not bytes"] = function()
	run(
		[[render(m.block({ input("a", { max_length = 2 }) })); handles.a.focus(); reactive.flush()]]
	)
	keys("漢", "字", "漢")
	eq(get("handles.a.value()"), "漢字")
end

T["look"] = new_set()

T["look"]["mask hides the text but keeps it in the value"] = function()
	run(
		[[render(m.block({ input("a", { value = "secret" }), input("b", { value = "pin", mask = "*" }) }))]]
	)
	run([[
		render(m.block({ input("a", { value = "secret", mask = true }), input("b", { value = "pin", mask = "*" }) }))
	]])
	local out = table.concat(get("lines()"), "\n")
	eq(out:find("secret", 1, true), nil)
	eq(out:find("pin", 1, true), nil)
	eq(out:find("••••••", 1, true) ~= nil, true)
	eq(out:find("***", 1, true) ~= nil, true)
	eq(get("{ handles.a.value(), handles.b.value() }"), { "secret", "pin" })
end

T["look"]["mask keeps the text hidden while typing"] = function()
	run([[render(m.block({ input("a", { mask = true }) })); handles.a.focus(); reactive.flush()]])
	keys("p", "w")
	child.lua("vim.cmd('redraw')")
	local screen = table.concat(vim.tbl_map(table.concat, child.get_screenshot().text), "\n")
	eq(screen:find("pw", 1, true), nil)
	eq(get("handles.a.value()"), "pw")
end

T["look"]["the placeholder shows only while empty"] = function()
	run(
		[[val = m.signal(""); render(m.block({ input("a", { value = val, placeholder = "Type here" }) }))]]
	)
	eq(get("lines()[1]"), "Type here")
	eq(get("val()"), "")
	run([[val("x"); reactive.flush()]])
	eq(get("lines()[1]"), "x")
end

T["look"]["default_value is the start of an input with no value"] = function()
	run([[render(m.block({ input("a", { default_value = "hello" }) }))]])
	eq(get("lines()[1]"), "hello")
	eq(get("handles.a.value()"), "hello")
end

T["disabled"] = new_set()

T["disabled"]["takes no focus, until it is enabled"] = function()
	run([[
		off = m.signal(true)
		render(m.block({ input("a", { value = "v", disabled = off }) }))
		handles.a.focus()
		reactive.flush()
	]])
	eq(get("handles.a.is_focused()"), false)
	eq(get("calls.focus"), 0)
	run([[off(false); reactive.flush(); handles.a.focus(); reactive.flush()]])
	eq(get("handles.a.is_focused()"), true)
end

T["disabled"]["becoming disabled while focused lets go"] = function()
	run([[
		off = m.signal(false)
		render(m.block({ input("a", { value = "v", disabled = off }) }))
		handles.a.focus()
		reactive.flush()
		off(true)
		reactive.flush()
	]])
	eq(get("handles.a.is_focused()"), false)
	eq(get("vim.bo[win.buf].modifiable"), false)
end

T["focus order"] = new_set()

T["focus order"]["Tab goes through the inputs in order, and round"] = function()
	run([[
		render(m.block({ input("a"), m.block("text"), input("b"), input("c") }))
		handles.a.focus()
		reactive.flush()
	]])
	local function which()
		for _, name in ipairs({ "a", "b", "c" }) do
			if get(("handles.%s.is_focused()"):format(name)) then
				return name
			end
		end
	end
	local seen = { which() }
	for _ = 1, 3 do
		keys("<Tab>")
		seen[#seen + 1] = which()
	end
	keys("<S-Tab>")
	seen[#seen + 1] = which()
	eq(seen, { "a", "b", "c", "a", "c" })
end

T["focus order"]["auto_focus takes the focus as it mounts"] = function()
	run([[render(m.block({ input("a"), input("b", { auto_focus = true }) }))]])
	eq(get("{ handles.a.is_focused(), handles.b.is_focused() }"), { false, true })
	eq(get("vim.fn.mode()"), "i")
end

T["focus order"]["enter on an input from the view gives it the focus"] = function()
	run([[render(m.block({ m.block("top"), input("a", { value = "v" }) }))]])
	run([[vim.api.nvim_win_set_cursor(0, { 2, 0 }); vim.cmd("doautocmd CursorMoved")]])
	keys("<CR>")
	eq(get("handles.a.is_focused()"), true)
end

T["values"] = new_set()

T["values"]["a signal set while typing changes the text under the cursor"] = function()
	run(
		[[val = m.signal("abc"); render(m.block({ input("a", { value = val }) })); handles.a.focus(); reactive.flush()]]
	)
	run([[val("xyz"); reactive.flush()]])
	eq(get("vim.api.nvim_get_current_line()"), "xyz")
	keys("!")
	eq(get("val()"), "xyz!")
end

T["values"]["a value that is only a getter keeps its text"] = function()
	run(
		[[render(m.block({ input("a", { value = function() return "fixed" end, on_change = function() end }) })); handles.a.focus(); reactive.flush()]]
	)
	keys("x", "y")
	eq(get("handles.a.value()"), "fixed")
	eq(get("vim.api.nvim_get_current_line()"), "fixed")
end

T["values"]["readline keys in Insert mode"] = function()
	run(
		[[render(m.block({ input("a", { value = "hello world" }) })); handles.a.focus(); reactive.flush()]]
	)
	keys("<C-a>", ">", "<C-e>", "<")
	eq(get("handles.a.value()"), ">hello world<")
	keys("<C-a>", "<Right>", "<Right>", "<C-k>")
	eq(get("handles.a.value()"), ">h")
end

T["values"]["BS at the start and Del at the end join nothing"] = function()
	run(
		[[render(m.block({ m.block("above"), input("a", { value = "ab" }), m.block("below") })); handles.a.focus(); reactive.flush()]]
	)
	keys("<C-a>", "<BS>", "<C-e>", "<Del>")
	eq(get("lines()"), { "above", "ab", "below" })
	eq(get("handles.a.value()"), "ab")
end

T["mount"] = new_set()

T["mount"]["an input that goes while focused lets go cleanly"] = function()
	run([[
		open = m.signal(true)
		render(m.block({ m.block("top"), m.show(open, function() return input("a", { value = "v" }) end) }))
		handles.a.focus()
		reactive.flush()
		open(false)
		reactive.flush()
	]])
	eq(get("view.focused_input"), vim.NIL)
	eq(get("vim.bo[win.buf].modifiable"), false)
	eq(get("vim.fn.mode()"), "n")
	eq(get("lines()"), { "top" })
end

T["mount"]["the view keeps its rows while an input above them grows"] = function()
	run(
		[[render(m.block({ input("a", { width = "auto", value = "x" }), m.block("below") })); handles.a.focus(); reactive.flush()]]
	)
	keys("y", "y", "y")
	eq(get("lines()[2]"), "below")
end

return T

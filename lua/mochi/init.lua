--- `local m = require("mochi")`: the elements and what builds them. It also
--- has the functions of `mochi.reactive` that components use: `signal`,
--- `memo`, `effect`, `untrack`, `on_cleanup`, `provide` and `inject`.
---@class mochi: mochi.factory.element
---@field private setup any
local M = {}

require("mochi.global")

local reactive = require("mochi.reactive")
M.signal = reactive.signal
M.memo = reactive.memo
M.effect = reactive.effect
M.untrack = reactive.untrack
M.on_cleanup = reactive.on_cleanup
M.provide = reactive.provide
M.inject = reactive.inject

--- The view a component is rendered in.
---@return mochi.view
function M.use_view()
	local view = reactive.inject(Mochi.view.CONTEXT)
	assert(view, "`use_view` must be called inside a component")
	return view
end

--- Gives the key the `desc` of the binding it runs now, so that `?` lists
--- what the key does now: a popup's `q` says what it closes while it is
--- open, and the window's own `q` comes back once it has gone.
---@param win mochi.window
---@param stack { spec: mochi.window.Keys, [integer]: { opts?: table, desc?: string } }
local function describe(win, stack)
	local top = stack[#stack]
	local desc = top.opts and top.opts.desc or top.desc
	-- The view's press is the window's own key until a component takes it.
	if stack.spec._window ~= nil then
		stack.spec._window = #stack == 1
	end
	if stack.spec.desc ~= desc then
		stack.spec.desc = desc
		if win:buf_valid() then
			win:_keymap_set(stack.spec)
		end
	end
end

--- Gives a key back to Vim, as if no mapping had it: with the count and the
--- register typed before it, and ahead of what is typed after it, so `d` of
--- `dw` waits for its motion.
---@param mode string
---@param lhs string
local function native(mode, lhs)
	local keys = vim.keycode(lhs)
	if mode == "n" then
		local count = vim.v.count > 0 and tostring(vim.v.count) or ""
		keys = "\"" .. vim.v.register .. count .. keys
	end
	vim.api.nvim_feedkeys(keys, "in", false)
end

--- Binds a key for as long as the calling component stays mounted. Give it a
--- `desc`: the window's `?` lists it.
---
--- While an input of the view has the focus the key is Vim's: an input is
--- edited with Vim's own keys, so a `d` of the view does not take the `d` of
--- `dw`. Keys the input takes itself, such as `<CR>` and `<Esc>`, are its own.
---@param lhs string
---@param fn function
---@param opts? vim.keymap.set.Opts|{ mode?: string|string[] }
function M.use_key(lhs, fn, opts)
	opts = vim.deepcopy(opts or {})
	local mode = opts.mode or "n"
	opts.mode = nil

	local modes = type(mode) == "table" and mode or { mode }
	local view = M.use_view()
	local win = view.win

	-- Components can overlap, such as pages during a slide, so the latest one wins
	-- and the key goes back to the one before it when that unmounts, or to the
	-- view's own press when it was a press key, or to the window's own key,
	-- such as `q`, when the window had one.
	for _, m in ipairs(modes) do
		local id = m .. " " .. lhs
		local stack = view.key_stacks[id]
		if not stack then
			stack = {}
			view.key_stacks[id] = stack
			win:map(m, lhs, function()
				-- An input in a window of its own never gets the view's keys;
				-- one edited in place, in the view's buffer, gives them to Vim.
				if view.focused_input then
					return native(m, lhs)
				end
				stack[#stack].fn()
			end, vim.deepcopy(opts))
			stack.spec = win.keys[#win.keys]
		end

		local entry = { fn = fn, opts = opts }
		table.insert(stack, entry)
		if stack.spec then
			describe(win, stack)
		end

		reactive.on_cleanup(function()
			for i, other in ipairs(stack) do
				if other == entry then
					table.remove(stack, i)
					break
				end
			end

			if #stack > 0 then
				if stack.spec then
					describe(win, stack)
				end
				return
			end
			view.key_stacks[id] = nil
			-- Take away this binding only; a key the window had before it is
			-- set again.
			for i, spec in ipairs(win.keys) do
				if spec == stack.spec then
					table.remove(win.keys, i)
					break
				end
			end
			local before
			for _, spec in ipairs(win.keys) do
				if spec[1] == lhs and (spec.mode or "n") == m then
					before = spec
				end
			end
			if not win:buf_valid() then
				return
			end
			if before then
				win:_keymap_set(before)
			else
				pcall(vim.keymap.del, m, lhs, { buffer = win.buf })
			end
		end)
	end
end

--- A number that animates towards the values written to it.
---@see mochi.animate.value
---@param initial number
---@param defaults? mochi.animate.value_opts
---@return fun(target?: number, opts?: mochi.animate.value_opts): number
function M.animated(initial, defaults)
	return Mochi.animate.value(initial, defaults)
end

--- Cycles through values, such as a loader.
---@see mochi.animate.frames
---@generic T
---@param values T[]
---@param opts? { interval?: number } ms per value, 80 by default
---@return fun(): T
function M.frames(values, opts)
	return Mochi.animate.frames(values, opts)
end

--- A bar with eighths of a cell of precision.
---@see mochi.view.components.progress
---@param props mochi.view.progress
---@return mochi.element
function M.progress(props)
	return require("mochi.view.components").progress(props)
end

--- Code, colored by tree-sitter when given a `lang`, as Neovim colors it in a
--- buffer. Lines break at each "\n". Inline, as HTML `code` is: give it
--- `display = "block"` for a block of code. Without a `lang`, or a parser for
--- it, plain text in the `code` style.
---@param props mochi.view.code|string|fun(): string
---@param style? mochi.factory.element.style
---@return mochi.element
function M.code(props, style)
	return require("mochi.view.components").code(props, style)
end

--- An image, drawn over its box in the layout.
---@see mochi.view.mount.image
---@param props mochi.image.props
---@return mochi.element
function M.image(props)
	return require("mochi.view.mount").image(props)
end

--- Cells drawn by `draw`, which runs again whenever a signal it reads changes
--- and lays nothing out: for games, plots and effects.
---@see mochi.view.mount.canvas
---@param props mochi.canvas.props
---@return mochi.element
function M.canvas(props)
	return require("mochi.view.mount").canvas(props)
end

--- A text input, edited with Vim's own keys once it is pressed (`<CR>` or a
--- click). `value` takes a signal that holds what is typed. Use
--- `white_space = "pre-wrap"` for several lines.
---@param props? mochi.input.props
---@param style? mochi.factory.element.style
---@return mochi.element
---@see mochi.view.mount.input
function M.input(props, style)
	return require("mochi.view.mount").input(props, style)
end

--- An animated mark for work in progress, a random one unless named.
---@see mochi.view.components.loader
---@param props? mochi.view.loader
---@return mochi.element
function M.loader(props)
	return require("mochi.view.components").loader(props)
end

--- Presets of the `transition`, `starting` and `leaving` props: `collapse`
--- and `slide`.
---@see mochi.motion
M.motion = require("mochi.motion")

--- Renders `content` while `when()` is truthy, and `fallback` otherwise.
---@see mochi.view.mount.show
---@param when fun(): any
---@param content any element, or a function called on each mount
---@param fallback? any
---@return mochi.element
function M.show(when, content, fallback)
	return require("mochi.view.mount").show(when, content, fallback)
end

--- A keyed list: `render` runs once per key, and only the rows whose key comes
--- or goes mount or unmount. Read `item()` and `index()` inside functions to
--- follow replacements and reorders while keeping row-local state.
---@generic T
---@param list fun(): T[]
---@param render fun(item: (fun(): T), index: (fun(): integer)): any
---@param opts? { key?: fun(item: T): any }
---@return mochi.element
function M.each(list, render, opts)
	return require("mochi.view.mount").each(list, render, opts)
end

setmetatable(M, { ---@diagnostic disable-line: param-type-mismatch
	__call = function(_, ...)
		return Mochi.factory.element(...)
	end,
	-- The element functions, such as `m.block` and `m.grid`. A name that is none
	-- of them is a mistake, said at once rather than drawn as a block.
	__index = function(t, k)
		local factory = Mochi.factory.element
		local fn = k ~= "call" and rawget(factory, k)
		if type(fn) ~= "function" then
			error(("mochi has no `m.%s`"):format(tostring(k)), 2)
		end
		t[k] = fn
		return fn
	end,
})

---@private
---@param opts? table
function M.setup(opts)
	Mochi.config.user = Mochi.config.merge(Mochi.config.user, opts or {})
	local animate = Mochi.config.user.animate or {}
	Mochi.animate.vrr = animate.vrr ~= false
	Mochi.animate.set_fps(animate.fps or 60)
end

return M

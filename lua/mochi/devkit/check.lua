--- A check of a UI without a screen: every open view as text, with what is
--- cut off and what is highlighted, keys typed into it, and what is left
--- running after it closes. For headless scripts, an agent's above all.

local reactive = require("mochi.reactive")

---@class mochi.devkit.check
local M = {}

---@class mochi.devkit.check.dump_opts
---@field label? string a heading for this dump, such as `"after j"`
---@field highlights? boolean list the text under each highlight (true)
---@field print? boolean print the lines too (true)

---@class mochi.devkit.check.leaks
---@field views integer views still in `Mochi.views`
---@field animations integer animations still running, as `Mochi.animate.count()`
---@field timers integer? `vim.uv` timers made since `track_timers()` and not closed; nil without it

---@type uv.uv_timer_t[]?
local timers

--- From now on, counts the `vim.uv` timers made, so `leaks()` can say which
--- were not closed. Call it before the UI opens.
function M.track_timers()
	if timers then
		return
	end
	timers = {}
	local new_timer = vim.uv.new_timer
	---@diagnostic disable-next-line: duplicate-set-field
	vim.uv.new_timer = function(...)
		local timer = new_timer(...)
		if timer then
			timers[#timers + 1] = timer
		end
		return timer
	end
end

---@return integer?
local function open_timers()
	if not timers then
		return nil
	end
	local n = 0
	for _, timer in ipairs(timers) do
		if not timer:is_closing() then
			n = n + 1
		end
	end
	return n
end

--- What is still running: views, animations and, after `track_timers()`,
--- timers. All are 0 once a UI has closed cleanly; a UI with `m.loader` or
--- `m.animated` needs one frame (`vim.wait(30, function() return false end)`)
--- for its clock to stop.
---@return mochi.devkit.check.leaks
function M.leaks()
	reactive.flush()
	return {
		views = vim.tbl_count(Mochi.views),
		animations = Mochi.animate.count(),
		timers = open_timers(),
	}
end

--- Every open view as text, after applying pending updates: its size, each
--- line numbered, a warning for lines past its last row or its right edge,
--- and the text under each highlight. Read it for borders, alignment,
--- spacing and truncation.
---@param opts? mochi.devkit.check.dump_opts
---@return string[] lines what it printed
function M.dump(opts)
	opts = opts or {}
	reactive.flush()
	local out = {}
	local function add(fmt, ...)
		out[#out + 1] = select("#", ...) > 0 and fmt:format(...) or fmt
	end
	local leaks = M.leaks()
	add(
		"=== %s (views=%d, animations=%d%s) ===",
		opts.label or "dump",
		leaks.views,
		leaks.animations,
		leaks.timers and (", timers=" .. leaks.timers) or ""
	)
	for view in pairs(Mochi.views) do
		local win, buf = view.win.win, view.win.buf
		if win and vim.api.nvim_win_is_valid(win) then
			local cols, rows = vim.api.nvim_win_get_width(win), vim.api.nvim_win_get_height(win)
			local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
			local marks = view:highlights()
			add("-- view %dx%d (%d lines, %d highlights) --", cols, rows, #lines, #marks)
			if #lines > rows then
				add("WARN: clipped vertically (%d lines > %d rows)", #lines, rows)
			end
			for i, line in ipairs(lines) do
				local width = vim.api.nvim_win_call(win, function()
					return vim.fn.strdisplaywidth(line)
				end)
				local flag = width > cols and ("  <-- OVERFLOW (%d > %d)"):format(width, cols) or ""
				add("%2d | %s%s", i, line, flag)
			end
			if opts.highlights ~= false then
				for _, mark in ipairs(marks) do
					local line = lines[mark[2] + 1] or ""
					local text = vim.trim(line:sub(mark[3] + 1, mark[4].end_col))
					if text ~= "" then
						add("   hl %-16s %q", mark[4].hl_group, text)
					end
				end
			end
		end
	end
	if opts.print ~= false then
		print(table.concat(out, "\n"))
	end
	return out
end

--- Types keys as the user would (`"j"`, `"<CR>"`, `"q"`), runs what they
--- map to, and applies the updates. Keys sent from a script fire no
--- `CursorMoved`, so it fires one after them, which moves `snap` onto a
--- button and runs `on_hover`: once, at the end, so move a `snap` cursor one
--- key a call (`feed("j")`, not `feed("jjj")`). Text for an `m.input` goes in
--- one call with the key that starts Insert mode (`feed("ihello<Esc>")`):
--- each call ends Insert mode.
---@param keys string
function M.feed(keys)
	vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(keys, true, false, true), "tx", false)
	local buf = vim.api.nvim_get_current_buf()
	vim.api.nvim_exec_autocmds("CursorMoved", { buffer = buf, modeline = false })
	reactive.flush()
end

return M

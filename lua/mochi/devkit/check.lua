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
---@field timers integer? `vim.uv` timers made since `track_timers()`, not by other plugins, and not closed; nil without it

---@type uv.uv_timer_t[]?
local timers

---@param path string
---@return string
local function norm(path)
	return (vim.fs.normalize(path):gsub("/+$", ""))
end

---@param path string
---@param dir string
---@return boolean
local function inside(path, dir)
	return path == dir or path:sub(1, #dir + 1) == dir .. "/"
end

-- mochi's own folder: lua/mochi/devkit/check.lua, three levels down.
local MOCHI = norm(vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h:h:h"))

--- The file of the innermost Lua code that made a timer, past the wrapper
--- and Neovim's own runtime, such as `vim.defer_fn` or `vim.system`.
---@return string?
local function maker()
	local runtime = norm(vim.env.VIMRUNTIME or "")
	for level = 3, 50 do
		local info = debug.getinfo(level, "S")
		if not info then
			return nil
		end
		if info.source:sub(1, 1) == "@" then
			local path = norm(vim.fn.fnamemodify(info.source:sub(2), ":p"))
			if runtime == "" or not inside(path, runtime) then
				return path
			end
		end
	end
end

--- Whether a timer made by `path` is another plugin's, such as one a
--- completion plugin starts when a window opens: a file in a 'runtimepath'
--- folder other than mochi's, the config's, or the one the cwd is in.
---@param path string?
---@return boolean
local function foreign(path)
	if not path then
		return false
	end
	local cwd, config = norm(vim.fn.getcwd()), norm(vim.fn.stdpath("config"))
	for _, dir in ipairs(vim.api.nvim_list_runtime_paths()) do
		dir = norm(dir)
		if inside(path, dir) and dir ~= MOCHI and dir ~= config and not inside(cwd, dir) then
			return true
		end
	end
	return false
end

--- From now on, counts the `vim.uv` timers made, so `leaks()` can say which
--- were not closed. Call it before the UI opens. Timers that other plugins
--- make are not counted, so a config with plugins of its own still reads 0.
function M.track_timers()
	if timers then
		return
	end
	timers = {}
	local new_timer = vim.uv.new_timer
	---@diagnostic disable-next-line: duplicate-set-field
	vim.uv.new_timer = function(...)
		local timer = new_timer(...)
		if timer and not foreign(maker()) then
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

---@param chunks table[]
---@return string
local function virt_text_str(chunks)
	local parts = {}
	for _, chunk in ipairs(chunks) do
		parts[#parts + 1] = chunk[1]
	end
	return table.concat(parts)
end

--- Builds the displayed text of one buffer row by splicing `inline` virtual
--- text extmarks and applying active `conceal` ranges (such as a focused
--- `m.input`'s borders, placeholder, siblings, mask, or horizontal scroll).
---@param buf integer
---@param win integer
---@param row integer 0-indexed row
---@param line string raw buffer line
---@return string
local function rendered_line(buf, win, row, line)
	local marks = vim.api.nvim_buf_get_extmarks(
		buf,
		-1,
		{ row, 0 },
		{ row, -1 },
		{ details = true }
	)
	if #marks == 0 then
		return line
	end
	local conceallevel =
		vim.api.nvim_get_option_value("conceallevel", { scope = "local", win = win })
	local inlines, conceals = {}, {}
	for _, mark in ipairs(marks) do
		local id, col, d = mark[1], mark[3], mark[4]
		if d.virt_text and d.virt_text_pos == "inline" then
			inlines[#inlines + 1] = {
				col = col,
				grav = d.right_gravity and 1 or 0,
				id = id,
				text = virt_text_str(d.virt_text),
			}
		elseif conceallevel > 0 and d.conceal ~= nil and d.end_col and d.end_col > col then
			if conceallevel >= 2 or d.conceal ~= "" then
				conceals[#conceals + 1] = { start_col = col, end_col = d.end_col, repl = d.conceal }
			end
		end
	end
	if #inlines == 0 and #conceals == 0 then
		return line
	end
	table.sort(inlines, function(a, b)
		if a.col ~= b.col then
			return a.col < b.col
		end
		if a.grav ~= b.grav then
			return a.grav < b.grav
		end
		return a.id < b.id
	end)
	table.sort(conceals, function(a, b)
		if a.start_col ~= b.start_col then
			return a.start_col < b.start_col
		end
		return a.end_col > b.end_col
	end)

	local len = #line
	local out = {}
	local pos, ii, ci = 0, 1, 1
	local function flush_inlines_up_to(col)
		while ii <= #inlines and inlines[ii].col <= col do
			out[#out + 1] = inlines[ii].text
			ii = ii + 1
		end
	end

	while pos < len do
		flush_inlines_up_to(pos)
		while ci <= #conceals and conceals[ci].end_col <= pos do
			ci = ci + 1
		end
		local c = conceals[ci]
		if c and c.start_col <= pos then
			local ce = math.min(c.end_col, len)
			out[#out + 1] = c.repl
			pos = ce
			ci = ci + 1
		else
			local stop = len
			if c and c.start_col < stop then
				stop = c.start_col
			end
			if ii <= #inlines and inlines[ii].col > pos and inlines[ii].col < stop then
				stop = inlines[ii].col
			end
			out[#out + 1] = line:sub(pos + 1, stop)
			pos = stop
		end
	end
	flush_inlines_up_to(math.huge)
	return table.concat(out)
end

--- What is still running: views, animations and, after `track_timers()`,
--- timers. All are 0 once a UI has closed cleanly.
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
--- line numbered (with `inline` virtual text and active `conceal` applied,
--- so focused `m.input` rows show their borders, placeholder, and siblings),
--- warnings for lines past the last row (`WARN: clipped vertically`) or the
--- right edge (`<-- OVERFLOW`), and the text under each highlight. Read it
--- for borders, alignment, spacing and truncation.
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
				local shown = rendered_line(buf, win, i - 1, line)
				local width = vim.api.nvim_win_call(win, function()
					return vim.fn.strdisplaywidth(shown)
				end)
				local flag = width > cols and ("  <-- OVERFLOW (%d > %d)"):format(width, cols) or ""
				add("%2d | %s%s", i, shown, flag)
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

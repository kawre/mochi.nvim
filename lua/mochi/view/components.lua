--- Small elements built from the primitives.

---@class mochi.view.components
local M = {}

local PARTS = { "▏", "▎", "▍", "▌", "▋", "▊", "▉" }

--- The text of a bar, with eighths of a cell of precision.
---@param value number from 0 to 1
---@param width integer
---@return string
function M.bar(value, width)
	local eighths = math.floor(math.max(math.min(value, 1), 0) * width * 8 + 0.5)
	local full = math.floor(eighths / 8)
	return ("█"):rep(full) .. (PARTS[eighths % 8] or "")
end

---@class mochi.view.progress: mochi.node.props
---@field value? number|fun(): number? from 0 to 1. Left out, or nil, as HTML `<progress>` with no value: a segment slides back and forth until there is one
---@field width? integer|mochi.length|fun(): integer|mochi.length as any box: cells, `"full"` for its parent's or grid cell's width, or `grow` in a flex row. 10 cells when left out, as HTML `<progress>` has a width of its own
---@field style? mochi.factory.element.style|fun(): mochi.factory.element.style? color of the bar
---@field track? mochi.factory.element.style|fun(): mochi.factory.element.style? background behind it

-- How long the sliding segment takes there and back, and the steps of that
-- the clock wakes for: it moves in whole cells, so sleeping between is free.
local SLIDE_PERIOD = 1800
local SLIDE_STEPS = 96

--- Where the sliding segment of a bar with no value starts, and its text,
--- for a phase from 0 to 1: there and back, slowing at each end.
---@param phase number
---@param cells integer
---@return integer start
---@return string text
function M.slide(phase, cells)
	local t = phase < 0.5 and phase * 2 or 2 - phase * 2
	t = t * t * (3 - 2 * t)
	local len = math.min(cells, math.max(1, math.floor(cells / 3 + 0.5)))
	return math.floor(t * (cells - len) + 0.5), ("█"):rep(len)
end

local Progress

---@param props mochi.view.progress
---@param phase? fun(): number where the segment of a bar with no value is
---@param canvas? boolean draw on a canvas whatever the size, as the segment does
---@return mochi.element
local function progress(props, phase, canvas)
	local m = require("mochi")
	local value, style, track = props.value, props.style, props.track

	local function read(v)
		if type(v) == "function" then
			return v()
		end
		return v
	end

	--- Where the bar starts in `cells`, and its text.
	---@return integer, string
	local function shape(cells)
		local current = read(value)
		if current == nil then
			return M.slide(phase and phase() or 0, cells)
		end
		return 0, M.bar(current, cells)
	end

	local width = props.width
	if width == nil then
		width = 10
	end
	local sized = props.grow or props.shrink or props.basis or props.min_width or props.max_width
	if not canvas and not sized and (type(width) == "number" or type(width) == "function") then
		-- A count of cells: inline text, which is cheaper than a canvas.
		return m.inline({
			style = track,
			width = width,
			m.inline(function()
				return M.bar(read(value) or 0, read(width))
			end, style),
		})
	end

	-- Any other size (`"full"`, `grow`, ...) is known only after layout: a
	-- canvas is told the width it got. The track fills its cells, and as its
	-- own style it shows behind the bar too, the last eighth's included.
	local box = {}
	for k, v in pairs(props) do
		if k ~= "value" and k ~= "style" and k ~= "track" then
			box[k] = v
		end
	end
	box.width = width
	box.height = box.height or 1
	box.style = track
	box.draw = function(ctx)
		ctx:clear(" ", read(track))
		local start, text = shape(ctx.width)
		ctx:text(start, 0, text, read(style))
	end
	return m.canvas(box)
end

--- A bar that shows fractions of a cell, so it can move smoothly. As HTML
--- `<progress>`: inline, 10 cells wide unless told otherwise, sized by the
--- box props any element takes (`width`, `grow`, `basis`, `min_width`, ...),
--- and with no `value` a segment sliding back and forth. Rows whose bars must
--- line up go in one `m.grid`, with the bars in a shared column at
--- `width = "full"`.
---@param props mochi.view.progress
function M.progress(props)
	if type(props.value) == "number" then
		return progress(props)
	end
	local m = require("mochi")
	-- A value that can be missing needs a clock, owned by where the bar is
	-- mounted: a component, as a loader is.
	Progress = Progress
		or m.component(function(p)
			local phase = m.signal(0)
			-- Written only when it changes, as a signal is: the bar is rebuilt when
			-- the value comes or goes, not each time it moves.
			local sliding = m.signal(false)
			m.effect(function()
				local current = p.value
				if type(current) == "function" then
					current = current()
				end
				sliding(current == nil)
			end)
			m.effect(function()
				if sliding() then
					require("mochi.animate").run({
						duration = SLIDE_PERIOD,
						easing = "linear",
						loop = true,
						next = function(running)
							local step = SLIDE_PERIOD / SLIDE_STEPS
							return step - running % step
						end,
						update = function(t)
							phase(math.floor(t * SLIDE_STEPS) / SLIDE_STEPS)
						end,
					})
				end
			end)
			-- A bar with a value stays the inline text it is; only while there is
			-- none is it a canvas, which draws the segment anywhere with no layout.
			return function()
				return progress(p, phase, sliding())
			end
		end)
	return Progress(props)
end

--- Frames of a tail circling the edge of one braille cell, two columns of
--- four dots.
---@param tail integer dots lit at once
---@return string[]
local function snake(tail)
	-- Dot bits by column, then by row.
	local bits = { { 0x01, 0x02, 0x04, 0x40 }, { 0x08, 0x10, 0x20, 0x80 } }
	-- Clockwise from the top left.
	local path = { { 1, 1 }, { 2, 1 }, { 2, 2 }, { 2, 3 }, { 2, 4 }, { 1, 4 }, { 1, 3 }, { 1, 2 } }

	local frames = {}
	for start = 1, #path do
		local cell = 0
		for offset = 0, tail - 1 do
			local dot = path[(start + offset - 1) % #path + 1]
			cell = bit.bor(cell, bits[dot[1]][dot[2]])
		end
		frames[start] = vim.fn.nr2char(0x2800 + cell)
	end
	return frames
end

--- Nerd Font icons from `first` to `last`, codepoints in order.
---@param first integer
---@param last integer
---@return string[]
local function icons(first, last)
	local frames = {}
	for codepoint = first, last do
		frames[#frames + 1] = vim.fn.nr2char(codepoint)
	end
	return frames
end

local function glyphs(...)
	return vim.tbl_map(vim.fn.nr2char, { ... })
end

---@class mochi.view.loader_def
---@field frames string[]
---@field interval integer ms per frame
---@field nerd_font? true needs a Nerd Font to show

--- Animated marks for work in progress, each one cell wide. Some spin, others
--- fill, grow, fade or bloom. Those marked `nerd_font` need a Nerd Font;
--- `pick` draws from some of them.
---@type table<string, mochi.view.loader_def>
M.loaders = {
	-- Braille and blocks.
	dots = {
		frames = { "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" },
		interval = 80,
	},
	orbit = { frames = { "⣾", "⣽", "⣻", "⢿", "⡿", "⣟", "⣯", "⣷" }, interval = 90 },
	snake = { frames = snake(3), interval = 80 },
	bounce = { frames = { "⠁", "⠂", "⠄", "⡀", "⠄", "⠂" }, interval = 110 },
	pulse = {
		frames = {
			"▁",
			"▂",
			"▃",
			"▄",
			"▅",
			"▆",
			"▇",
			"▆",
			"▅",
			"▄",
			"▃",
			"▂",
		},
		interval = 80,
	},
	quadrant = { frames = { "▘", "▝", "▗", "▖" }, interval = 120 },
	flip = { frames = { "▀", "▐", "▄", "▌" }, interval = 120 },
	fill = {
		frames = {
			"⠀",
			"⡀",
			"⡄",
			"⡆",
			"⡇",
			"⣇",
			"⣧",
			"⣷",
			"⣿",
			"⣷",
			"⣧",
			"⣇",
			"⡇",
			"⡆",
			"⡄",
			"⡀",
		},
		interval = 70,
	},
	grow = {
		frames = {
			"▏",
			"▎",
			"▍",
			"▌",
			"▋",
			"▊",
			"▉",
			"█",
			"▉",
			"▊",
			"▋",
			"▌",
			"▍",
			"▎",
		},
		interval = 70,
	},
	shade = { frames = { "░", "▒", "▓", "█", "▓", "▒" }, interval = 120 },

	-- Nerd Font icons: things that grow, open, turn or run out.
	-- A dot that grows into a flower and closes again.
	bloom = {
		-- circle_small, circle_medium, circle, flower_outline, flower
		frames = glyphs(0xF09DF, 0xF09DE, 0xF0765, 0xF09F0, 0xF024A, 0xF09F0, 0xF0765, 0xF09DE),
		interval = 120,
		nerd_font = true,
	},
	-- A seed that sprouts into a tulip and goes back to seed.
	sprout = {
		-- circle_small, seed_outline, seed, sprout_outline, sprout,
		-- flower_tulip_outline, flower_tulip
		frames = glyphs(
			0xF09DF,
			0xF0E63,
			0xF0E62,
			0xF0E67,
			0xF0E66,
			0xF09F2,
			0xF09F1,
			0xF09F2,
			0xF0E66,
			0xF0E67,
			0xF0E62,
			0xF0E63
		),
		interval = 130,
		nerd_font = true,
	},
	-- A dot that opens into a poppy full of pollen.
	poppy = {
		-- circle_small, circle_medium, circle, flower_pollen_outline,
		-- flower_pollen, flower_poppy
		frames = glyphs(
			0xF09DF,
			0xF09DE,
			0xF0765,
			0xF1886,
			0xF1885,
			0xF0D08,
			0xF1885,
			0xF1886,
			0xF0765,
			0xF09DE
		),
		interval = 120,
		nerd_font = true,
	},
	-- A dot that lights into a star and sparkles.
	twinkle = {
		-- circle_small, star_four_points_outline, star_four_points, creation, shimmer
		frames = glyphs(0xF09DF, 0xF0AE3, 0xF0AE2, 0xF0674, 0xF1545, 0xF0674, 0xF0AE2, 0xF0AE3),
		interval = 120,
		nerd_font = true,
	},
	-- A dot spreading in rings, as on water.
	ripple = {
		-- circle_small, circle_medium, circle, record_circle_outline,
		-- circle_double, circle_outline
		frames = glyphs(0xF09DF, 0xF09DE, 0xF0765, 0xF0EC3, 0xF0E95, 0xF0766, 0xF0E95, 0xF0EC3),
		interval = 110,
		nerd_font = true,
	},
	-- Every phase of the moon, new to new.
	moon = { frames = icons(0xE38D, 0xE3A8), interval = 70, nerd_font = true },
	-- The same phases, drawn in outline.
	moon_alt = {
		frames = vim.list_extend(icons(0xE3C8, 0xE3E2), glyphs(0xE3E3)),
		interval = 70,
		nerd_font = true,
	},
	-- Sand running from the top to the bottom.
	hourglass = { frames = glyphs(0xF251, 0xF252, 0xF253), interval = 300, nerd_font = true },
	-- The same, in four steps: full, running, run out and empty.
	-- timer_sand_full, timer_sand, timer_sand_complete, timer_sand_empty
	sand = { frames = glyphs(0xF078C, 0xF051F, 0xF199F, 0xF06AD), interval = 300, nerd_font = true },
}

--- How many cells the widest frame of a loader takes.
---@param loader mochi.view.loader_def
---@return integer
function M.loader_width(loader)
	local width = 0
	for _, frame in ipairs(loader.frames) do
		width = math.max(width, vim.api.nvim_strwidth(frame))
	end
	return width
end

-- A test keeps this list in step with `loaders`.
--- The loaders `m.loader` can draw.
---@alias mochi.view.loader_name
---| "bloom"
---| "bounce"
---| "dots"
---| "fill"
---| "flip"
---| "grow"
---| "hourglass"
---| "moon"
---| "moon_alt"
---| "orbit"
---| "poppy"
---| "pulse"
---| "quadrant"
---| "ripple"
---| "sand"
---| "shade"
---| "snake"
---| "sprout"
---| "twinkle"

---@class mochi.view.loader_pick
---@field nerd_font? boolean true for only the loaders that need a Nerd Font, false for only those that do not
---@field width? integer only the loaders this many cells wide
---@field names? mochi.view.loader_name[] only these loaders

--- Names of the loaders, in a stable order: all of them, or those `pick`
--- allows.
---@param pick? mochi.view.loader_pick
---@return string[]
function M.loader_names(pick)
	pick = pick or {}
	local allowed = pick.names and {}
	for _, name in ipairs(pick.names or {}) do
		allowed[name] = true
	end
	local names = {}
	for name, loader in pairs(M.loaders) do
		if
			(not allowed or allowed[name])
			and (pick.nerd_font == nil or pick.nerd_font == (loader.nerd_font == true))
			and (pick.width == nil or pick.width == M.loader_width(loader))
		then
			names[#names + 1] = name
		end
	end
	table.sort(names)
	return names
end

---@class mochi.view.loader
---@field name? mochi.view.loader_name which loader, a random one by default;
--- one that needs a Nerd Font turns into `dots` when `Mochi.util.nerd_font()`
--- says there is none, and the random one is drawn from those that do not
---@field pick? mochi.view.loader_pick which loaders the random one is drawn from
---@field style? mochi.factory.element.style|fun(): mochi.factory.element.style? color of the mark
---@field interval? integer ms per frame

local Loader

--- An animated character that runs for as long as it is shown.
---@param props? mochi.view.loader
function M.loader(props)
	local m = require("mochi")

	Loader = Loader
		or m.component(function(opts)
			local name = opts.name
			local nerd_font = Mochi.util.nerd_font()
			-- Without a Nerd Font, a loader that needs one turns into dots.
			if name and not nerd_font and M.loaders[name] and M.loaders[name].nerd_font then
				name = "dots"
			end
			if not name then
				local pick = opts.pick
				if not nerd_font and (not pick or pick.nerd_font == nil) then
					pick = vim.tbl_extend("force", pick or {}, { nerd_font = false })
				end
				local names = M.loader_names(pick)
				name = names[math.random(#names)]
					or error(("no loader matches %s"):format(vim.inspect(opts.pick)), 0)
			end
			local loader = M.loaders[name] or error(("unknown loader `%s`"):format(name), 0)

			local frame = m.frames(loader.frames, { interval = opts.interval or loader.interval })
			return m.inline(frame, opts.style)
		end)

	return Loader(props or {})
end

--- Highlights of `text` as tree-sitter colors it in a buffer: runs of
--- `{ text, group }` in order, `group` nil where nothing is captured. Languages
--- injected into it, such as a query in a string, get their own colors. With
--- no parser for `lang`, one run of the whole text.
---@param text string
---@param lang string a tree-sitter language, or a filetype that maps to one
---@return { [1]: string, [2]: string? }[]
function M.highlight(text, lang)
	if text == "" then
		return {}
	end
	lang = vim.treesitter.language.get_lang(lang) or lang
	local ok, parser = pcall(vim.treesitter.get_string_parser, text, lang)
	if not ok or not parser then
		return { { text } }
	end
	parser:parse(true)

	-- The group of each byte, and the priority it came with. A later capture of
	-- the same priority wins, as it does in a buffer, and an injected
	-- language is visited after the one it is in.
	local groups, priorities = {}, {}
	parser:for_each_tree(function(tree, ltree)
		local query = vim.treesitter.query.get(ltree:lang(), "highlights")
		if not query then
			return
		end
		local suffix = "." .. ltree:lang()
		for id, node, metadata in query:iter_captures(tree:root(), text) do
			local name = query.captures[id]
			if
				not name:match("^_")
				and name ~= "spell"
				and name ~= "nospell"
				and name ~= "conceal"
			then
				local group = "@" .. name .. suffix
				local priority = tonumber(
					metadata.priority or (metadata[id] and metadata[id].priority)
				) or 100
				local _, _, start, _, _, stop = node:range(true)
				for byte = start + 1, stop do
					if priority >= (priorities[byte] or 0) then
						groups[byte], priorities[byte] = group, priority
					end
				end
			end
		end
	end)

	local runs = {}
	local from = 1
	for byte = 2, #text + 1 do
		if byte > #text or groups[byte] ~= groups[from] then
			runs[#runs + 1] = { text:sub(from, byte - 1), groups[from] }
			from = byte
		end
	end
	return runs
end

---@class mochi.view.code: mochi.node.props
---@field lang? string tree-sitter language or filetype to color the code as, none for plain `code`
---@field [integer] string|fun(): string the code

local function code_text(children)
	if type(children) == "table" then
		return table.concat(vim.tbl_map(tostring, children))
	end
	return tostring(children or "")
end

--- Code, colored by tree-sitter when given a `lang`, as Neovim colors it in a
--- buffer. Lines break at each "\n". Inline, as HTML `code` is: give it
--- `display = "block"` for a block of code. Without a `lang`, or a parser for
--- it, plain text in the `code` style.
---@param props mochi.view.code|string|fun(): string
---@param style? mochi.factory.element.style
function M.code(props, style)
	local m = require("mochi")

	if type(props) ~= "table" or getmetatable(props) then
		props = { props }
	end

	local outer = {}
	local children = props.children
	local positional = {}
	for key, value in pairs(props) do
		if type(key) == "number" then
			positional[#positional + 1] = key
		elseif key ~= "lang" and key ~= "children" then
			outer[key] = value
		end
	end
	if children == nil then
		table.sort(positional)
		children = {}
		for i, key in ipairs(positional) do
			children[i] = props[key]
		end
		if #children == 1 then
			children = children[1]
		end
	end
	outer.style = style or outer.style
	if outer.style == nil then
		outer.style = { link = "MochiCode" }
	end

	local lang = props.lang
	local function render(text)
		if not lang then
			return text
		end
		local spans = {}
		for i, run in ipairs(M.highlight(text, lang)) do
			spans[i] = run[2] and m.inline(run[1], run[2]) or run[1]
		end
		return m.fragment({ children = spans })
	end

	if type(children) == "function" then
		outer.children = function()
			return render(code_text(children()))
		end
	else
		outer.children = render(code_text(children))
	end

	return m.inline(outer)
end

return M

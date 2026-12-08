-- A whole mochi.nvim app in one file: services you move through with j and k,
-- a panel that follows the selection, live logs from a timer, an actions
-- popup on <CR> and a toast. Read it top to bottom, or run it with
--
--   :luafile skills/mochi/example.lua
--
-- The patterns are in recipes.md, one at a time.
local m = require("mochi")

---------------------------------------------------------------------------
-- State. Signals are what the UI reads: write one and only the text, styles
-- and boxes that read it update. Nothing renders again.

local services = {
	{ name = "api", image = "node:20", cpu = 0.34 },
	{ name = "worker", image = "python:3.12", cpu = 0.71 },
	{ name = "cache", image = "redis:7", cpu = 0.05 },
}
local selected = m.signal(1)
local state = {} -- one signal per service: "up" or "down"
for i in ipairs(services) do
	state[i] = m.signal("up")
end

local toast = m.signal(nil)
local toast_timer = assert(vim.uv.new_timer())
--- Shows `text` for a moment. Restarting one timer stops an older toast from
--- clearing a newer one, and `App`'s cleanup closes it on exit.
local function flash(text)
	toast(text)
	toast_timer:stop()
	toast_timer:start(
		1500,
		0,
		vim.schedule_wrap(function()
			toast(nil)
		end)
	)
end

---------------------------------------------------------------------------
-- Pieces. A function that returns elements is a component; one that keeps
-- state or starts something uses `m.component`, so it has an owner that
-- cleans up when it unmounts.

local function Pill(status)
	-- A function as a prop is read again when the signals in it change.
	return m.inline({
		style = function()
			return status() == "up" and "DiffAdd" or "DiffDelete"
		end,
		m.inline(function()
			return " " .. status():upper() .. " "
		end),
	})
end

local function Row(i)
	return m.flex({
		justify = "between",
		style = function()
			return selected() == i and "Visual" or nil
		end,
		m.inline(" " .. services[i].name),
		Pill(state[i]),
	})
end

local Details = m.component(function()
	local function service()
		return services[selected()]
	end
	return m.block({
		border = "rounded",
		border_style = "FloatBorder",
		padding = { 0, 1 },
		m.block(function()
			return service().name
		end, "Title"),
		m.block(function()
			return service().image
		end, "Comment"),
		m.newl(),
		m.flex({
			gap = 1,
			m.inline("cpu"),
			m.progress({
				value = function()
					return state[selected()]() == "up" and service().cpu or 0
				end,
				width = 20,
				style = "DiffAdd",
				track = "CursorLine",
			}),
		}),
	})
end)

local LINES = { "GET /health 200", "GET /api/items 200", "POST /api/deploy 202", "cache miss" }

local Logs = m.component(function()
	local lines = m.signal({})
	local count = 0

	local timer = assert(vim.uv.new_timer())
	timer:start(
		400,
		400,
		vim.schedule_wrap(function()
			count = count + 1
			local next_lines = vim.list_slice(lines(), math.max(1, #lines() - 4), #lines())
			next_lines[#next_lines + 1] = { id = count, text = LINES[count % #LINES + 1] }
			lines(next_lines)
		end)
	)
	-- Runs when the view unmounts, which `close` below does.
	m.on_cleanup(function()
		timer:stop()
		timer:close()
	end)

	return m.block({
		m.block("logs", "Comment"),
		-- The key keeps a row's UI when the list changes. Read `line()` inside a
		-- function, or the row shows what it was first made with.
		m.each(lines, function(line)
			return m.block({
				white_space = "nowrap",
				overflow_x = "hidden",
				text_overflow = "…",
				m.inline(function()
					return line().text
				end),
			})
		end, {
			key = function(line)
				return line.id
			end,
		}),
	})
end)

--- The view first, then its window (SKILL.md, Pitfalls).
local function close(view, win)
	view:destroy()
	win:close()
end

--- The actions of a service, in a window of its own over a dimmed screen.
local function open_actions(i)
	local pop = Mochi.window({
		width = 30,
		height = 4,
		border = "rounded",
		-- Close is bold, at the top right; `?`, a hint, is faint below.
		title = {
			{ " " .. services[i].name .. "  ", "MochiTitle" },
			{ " q ", "MochiKey" },
			{ " close ", "MochiTitle" },
		},
		title_pos = "right",
		footer = { { " ? keys ", "MochiFaint" } },
		footer_pos = "right",
		enter = true,
		dim = 0.5,
	})
	local view = Mochi.view(pop, { snap = true })
	local function action(label, run)
		return m.button({
			on_press = function()
				close(view, pop)
				run()
			end,
			" " .. label,
		})
	end
	view:render(m.block({
		action("Restart", function()
			state[i]("up")
			flash(services[i].name .. " restarted")
		end),
		action("Stop", function()
			state[i]("down")
			flash(services[i].name .. " stopped")
		end),
	}))
	pop:map("n", "q", function()
		close(view, pop)
	end, { desc = "close" })
end

---------------------------------------------------------------------------
-- The app: it binds the keys and lays the pieces out.

local App = m.component(function()
	m.on_cleanup(function()
		toast_timer:stop()
		toast_timer:close()
	end)

	m.use_key("j", function()
		selected(selected() % #services + 1)
	end, { desc = "down" })
	m.use_key("k", function()
		selected((selected() - 2) % #services + 1)
	end, { desc = "up" })
	m.use_key("<CR>", function()
		open_actions(selected())
	end, { desc = "actions" })

	local rows = {}
	for i in ipairs(services) do
		rows[i] = Row(i)
	end

	return m.block({
		padding = { 1, 2 },
		m.flex({
			justify = "between",
			m.inline("services", "Title"),
			m.flex({ m.inline(" q ", "MochiKey"), m.inline(" close", "MochiTitle") }),
		}),
		m.flex({
			gap = 2,
			margin_top = 1,
			m.block({ width = 24, rows }),
			m.block({ grow = 1, min_width = 0, Details(), Logs() }),
		}),
		-- Hints to move around are faint; close is bold, at the top.
		m.block({ margin_top = 1, "↵ actions · ? keys", style = "MochiFaint" }),
		-- Laid out apart from the flow, shown while there is something to say.
		m.show(
			function()
				return toast() ~= nil
			end,
			m.block({
				position = "absolute",
				top = 0,
				right = 0,
				z = 10,
				border = "rounded",
				padding = { 0, 1 },
				m.inline(function()
					return toast() or ""
				end, "DiagnosticOk"),
			})
		),
	})
end)

local win = Mochi.window({
	position = "float",
	width = 0,
	height = 0,
	border = "none",
	minimal = true,
	enter = true,
	backdrop = false,
})
local view = Mochi.view(win, { hide_cursor = true })
view:render(App())

win:map("n", "q", function()
	close(view, win)
end, { desc = "close" })

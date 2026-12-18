---@module 'mini.test'

local new_set = MiniTest.new_set
local eq = MiniTest.expect.equality

require("mochi")
local r = require("mochi.reactive")

local T = new_set()

T["signal"] = new_set()

T["signal"]["reads and writes"] = function()
	local count = r.signal(1)
	eq(count(), 1)
	count(2)
	eq(count(), 2)
end

T["signal"]["accepts an updater function"] = function()
	local count = r.signal(1)
	count(function(c)
		return c + 1
	end)
	eq(count(), 2)
end

T["signal"]["can be set to nil"] = function()
	local value = r.signal(1)
	value(nil)
	eq(value(), nil)
end

T["effect"] = new_set()

T["effect"]["a live source releases a disposed subscriber"] = function()
	local source = r.signal(0)
	local weak = setmetatable({}, { __mode = "v" })
	do
		local effect = r.effect(function()
			source()
		end)
		weak[1] = effect
		r.dispose(effect)
	end
	-- A compiled trace keeps the closures it ran as constants until flushed.
	jit.flush()
	collectgarbage("collect")
	eq(weak[1] == nil, true)
	eq(source(), 0)
end

T["effect"]["runs immediately and after changes"] = function()
	local count, seen = r.signal(0), {}
	r.effect(function()
		seen[#seen + 1] = count()
	end)
	count(1)
	r.flush()
	eq(seen, { 0, 1 })
end

-- They ran in `pairs` order over a table keyed by the effects, which differs
-- from one session to the next, so a bug that depends on it came and went.
T["effect"]["run in the order they were made"] = function()
	local source, order = r.signal(0), {}
	for i = 1, 60 do
		r.effect(function()
			source()
			order[#order + 1] = i
		end)
	end
	order = {}
	source(1)
	r.flush()
	local expected = {}
	for i = 1, 60 do
		expected[i] = i
	end
	eq(order, expected)
end

T["effect"]["runs once for many writes"] = function()
	local count, runs = r.signal(0), 0
	r.effect(function()
		count()
		runs = runs + 1
	end)
	for i = 1, 100 do
		count(i)
	end
	r.flush()
	eq(runs, 2)
end

T["effect"]["ignores writes of the same value"] = function()
	local count, runs = r.signal(0), 0
	r.effect(function()
		count()
		runs = runs + 1
	end)
	count(0)
	r.flush()
	eq(runs, 1)
end

T["effect"]["tracks only what the last run read"] = function()
	local gate, a, b = r.signal(true), r.signal(0), r.signal(0)
	local runs = 0
	r.effect(function()
		runs = runs + 1
		if gate() then
			a()
		else
			b()
		end
	end)

	gate(false)
	r.flush()
	a(1)
	r.flush()
	eq(runs, 2)

	b(1)
	r.flush()
	eq(runs, 3)
end

T["effect"]["keeps working after an error"] = function()
	local notify = vim.notify
	vim.notify = function() end

	local count, other, seen = r.signal(0), r.signal(0), {}
	r.effect(function()
		if count() == 1 then
			error("boom")
		end
	end)
	r.effect(function()
		seen[#seen + 1] = other()
	end)

	count(1)
	other(1)
	r.flush()
	vim.wait(10)
	vim.notify = notify

	eq(seen, { 0, 1 })
end

T["effect"]["stops a runaway loop"] = function()
	local notify, reported = vim.notify, nil
	vim.notify = function(message)
		reported = message
	end

	local count = r.signal(0)
	local effect = r.effect(function()
		count(count() + 1)
	end)
	r.flush()
	vim.wait(10)
	vim.notify = notify
	r.dispose(effect)

	eq(reported ~= nil, true)
end

T["memo"] = new_set()

T["memo"]["computes lazily and caches"] = function()
	local count, runs = r.signal(1), 0
	local double = r.memo(function()
		runs = runs + 1
		return count() * 2
	end)
	eq(runs, 0)
	eq(double(), 2)
	eq(double(), 2)
	eq(runs, 1)

	count(2)
	eq(double(), 4)
end

T["memo"]["never shows a mix of old and new values"] = function()
	local a = r.signal(1)
	local b = r.memo(function()
		return a() + 1
	end)
	local c = r.memo(function()
		return a() + b()
	end)

	local seen = {}
	r.effect(function()
		seen[#seen + 1] = { a(), b(), c() }
	end)
	a(2)
	r.flush()

	eq(seen, { { 1, 2, 3 }, { 2, 3, 5 } })
end

T["owners"] = new_set()

T["owners"]["disposing stops effects and runs cleanups"] = function()
	local count, runs, cleaned = r.signal(0), 0, 0
	local _, owner = r.scope(function()
		r.on_cleanup(function()
			cleaned = cleaned + 1
		end)
		r.effect(function()
			count()
			runs = runs + 1
		end)
	end)

	r.dispose(owner)
	count(1)
	r.flush()

	eq(runs, 1)
	eq(cleaned, 1)
end

T["owners"]["effects dispose what they created before rerunning"] = function()
	local outer, inner = r.signal(0), r.signal(0)
	local inner_runs = 0
	r.effect(function()
		outer()
		r.effect(function()
			inner()
			inner_runs = inner_runs + 1
		end)
	end)

	outer(1)
	r.flush()
	inner(1)
	r.flush()

	-- First mount, the remount after `outer`, and one rerun of the live effect.
	eq(inner_runs, 3)
end

T["owners"]["a scope can outlive the effect creating it"] = function()
	local trigger, value, runs = r.signal(0), r.signal(0), 0
	local _, root = r.scope(function(parent)
		local created = false
		r.effect(function()
			trigger()
			if not created then
				created = true
				r.scope(function()
					r.effect(function()
						value()
						runs = runs + 1
					end)
				end, parent)
			end
		end)
	end)

	trigger(1)
	r.flush()
	value(1)
	r.flush()
	eq(runs, 2)

	r.dispose(root)
end

T["owners"]["disposed children are released"] = function()
	local _, root = r.scope(function(parent)
		for _ = 1, 100 do
			local _, child = r.scope(function() end, parent)
			r.dispose(child)
		end
		eq(parent.children == nil or vim.tbl_isempty(parent.children), true)
	end)
	r.dispose(root)
end

T["context"] = function()
	local seen
	r.scope(function()
		r.provide("theme", "dark")
		r.scope(function()
			seen = r.inject("theme")
		end)
	end)

	eq(seen, "dark")
	eq(r.inject("theme", "fallback"), "fallback")
end

T["signal"]["is told apart from other functions"] = function()
	local count = r.signal(0)
	eq(r.is_signal(count), true)
	eq(
		r.is_signal(r.memo(function()
			return 1
		end)),
		false
	)
	eq(r.is_signal(function() end), false)
	eq(r.is_signal({}), false)
	eq(r.is_signal(nil), false)
end

T["signal"]["an updater that keeps the value notifies no one"] = function()
	local count, runs = r.signal(3), 0
	r.effect(function()
		count()
		runs = runs + 1
	end)
	count(function(c)
		return c
	end)
	r.flush()
	eq(runs, 1)
	eq(count(5), 5)
end

T["effect"]["a write in one effect reaches another in the same flush"] = function()
	local source, derived = r.signal(1), r.signal(0)
	local seen = {}
	r.effect(function()
		derived(source() * 10)
	end)
	r.effect(function()
		seen[#seen + 1] = derived()
	end)
	source(2)
	r.flush()
	eq(seen, { 10, 20 })
end

T["effect"]["cleanups run before each rerun and once on dispose"] = function()
	local count = r.signal(0)
	local log = {}
	local effect = r.effect(function()
		local seen = count()
		r.on_cleanup(function()
			log[#log + 1] = "clean " .. seen
		end)
		log[#log + 1] = "run " .. seen
	end)
	count(1)
	r.flush()
	r.dispose(effect)
	r.dispose(effect)
	count(2)
	r.flush()
	eq(log, { "run 0", "clean 0", "run 1", "clean 1" })
end

T["untrack"] = new_set()

T["untrack"]["reads without following"] = function()
	local count, runs = r.signal(0), 0
	r.effect(function()
		r.untrack(count)
		runs = runs + 1
	end)
	count(1)
	r.flush()
	eq(runs, 1)
end

T["untrack"]["returns the value, and passes an error on with tracking restored"] = function()
	local tracked, hidden = r.signal(1), r.signal(2)
	local runs, got, caught = 0, nil, nil
	r.effect(function()
		runs = runs + 1
		got = r.untrack(function()
			return hidden() + 1
		end)
		caught = select(
			2,
			pcall(r.untrack, function()
				error("boom", 0)
			end)
		)
		-- Read after the error: the effect still follows it.
		tracked()
	end)
	eq(got, 3)
	eq(caught:match("^boom") ~= nil, true)

	hidden(10)
	r.flush()
	eq(runs, 1)
	tracked(5)
	r.flush()
	eq(runs, 2)
	eq(got, 11)
end

T["memo"]["an error is passed on, and the next read tries again"] = function()
	local fail, runs = r.signal(true), 0
	local value = r.memo(function()
		runs = runs + 1
		if fail() then
			error("not yet", 0)
		end
		return "ok"
	end)
	eq(select(2, pcall(value)):match("^not yet") ~= nil, true)
	eq(select(2, pcall(value)):match("^not yet") ~= nil, true)
	fail(false)
	eq(value(), "ok")
	eq(value(), "ok")
	eq(runs, 3)
end

T["memo"]["recomputes only when read after a change"] = function()
	local count, runs = r.signal(1), 0
	local double = r.memo(function()
		runs = runs + 1
		return count() * 2
	end)
	eq(double(), 2)
	count(2)
	count(3)
	count(4)
	eq(runs, 1)
	eq(double(), 8)
	eq(runs, 2)
end

T["memo"]["a chain of memos follows its source"] = function()
	local base = r.signal(1)
	local plus = r.memo(function()
		return base() + 1
	end)
	local times = r.memo(function()
		return plus() * 10
	end)
	local seen = {}
	r.effect(function()
		seen[#seen + 1] = times()
	end)
	base(2)
	r.flush()
	base(5)
	r.flush()
	eq(seen, { 20, 30, 60 })
end

T["owners"]["a scope returns what its function returns, and its owner"] = function()
	local value, owner = r.scope(function(created)
		return created
	end)
	eq(value, owner)
	eq(type(owner), "table")
	r.dispose(owner)
end

T["owners"]["a scope that fails is disposed, cleanups and all"] = function()
	local count, runs, cleaned = r.signal(0), 0, 0
	local ok, err = pcall(r.scope, function()
		r.on_cleanup(function()
			cleaned = cleaned + 1
		end)
		r.effect(function()
			count()
			runs = runs + 1
		end)
		error("failed", 0)
	end)
	eq(ok, false)
	eq(err:match("^failed") ~= nil, true)
	eq(cleaned, 1)
	count(1)
	r.flush()
	eq(runs, 1)
end

T["owners"]["on_cleanup with no owner does nothing"] = function()
	eq(pcall(r.on_cleanup, function() end), true)
end

T["owners"]["stats count what is alive"] = function()
	local before = r.stats()
	local _, owner = r.scope(function()
		r.effect(function() end)
		r.effect(function() end)
		r.memo(function() end)
	end)
	local during = r.stats()
	eq(during.effects - before.effects, 2)
	eq(during.memos - before.memos, 1)
	eq(during.scopes - before.scopes, 1)
	r.dispose(owner)
	local after = r.stats()
	eq(after.effects, before.effects)
	eq(after.memos, before.memos)
	eq(after.scopes, before.scopes)
	-- A copy: changing it changes nothing.
	after.effects = 100
	eq(r.stats().effects, before.effects)
end

T["context more"] = new_set()

T["context more"]["the nearest provide wins, and false is a value"] = function()
	local seen = {}
	r.scope(function()
		r.provide("key", "outer")
		r.provide("flag", false)
		r.scope(function()
			r.provide("key", "inner")
			seen.inner = r.inject("key")
			seen.flag = r.inject("flag", true)
		end)
		seen.outer = r.inject("key")
	end)
	eq(seen, { inner = "inner", outer = "outer", flag = false })
end

T["context more"]["provide needs an owner"] = function()
	eq(pcall(r.provide, "key", 1), false)
end

T["context more"]["an effect sees what its owner provides"] = function()
	local count, seen = r.signal(0), {}
	r.scope(function()
		r.provide("name", "view")
		r.effect(function()
			count()
			seen[#seen + 1] = r.inject("name")
		end)
	end)
	count(1)
	r.flush()
	eq(seen, { "view", "view" })
end

T["flush"] = new_set()

T["flush"]["a job runs once after the effects, however often it is queued"] = function()
	local count = r.signal(0)
	local log = {}
	r.effect(function()
		log[#log + 1] = "effect " .. count()
	end)
	local job = function()
		log[#log + 1] = "job"
	end
	count(1)
	r.after_flush(job)
	r.after_flush(job)
	r.flush()
	eq(log, { "effect 0", "effect 1", "job" })
	r.flush()
	eq(#log, 3)
end

T["flush"]["a cancelled job does not run"] = function()
	local ran = false
	local job = function()
		ran = true
	end
	r.after_flush(job)
	r.cancel_flush(job)
	r.cancel_flush(job)
	r.flush()
	eq(ran, false)
end

T["flush"]["forced says whether flush was asked for"] = function()
	local count, seen = r.signal(0), {}
	r.effect(function()
		count()
		seen[#seen + 1] = r.forced()
	end)
	count(1)
	r.flush()
	eq(seen, { false, true })
	eq(r.forced(), false)

	-- A scheduled flush is not forced.
	count(2)
	vim.wait(200, function()
		return #seen == 3
	end, 5)
	eq(seen[3], false)
end

T["flush"]["counts flushes and runs"] = function()
	local count = r.signal(0)
	r.effect(function()
		count()
	end)
	local before = r.stats()
	count(1)
	r.flush()
	local after = r.stats()
	eq(after.flushes > before.flushes, true)
	eq(after.runs - before.runs, 1)
end

return T

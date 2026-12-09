-- The global `Mochi`, so code can use `Mochi.window` and `Mochi.view` without
-- `require("mochi")` first. Cheap: each module loads the first time it is read.
-- A `Mochi` that is already there is left alone.
if vim.g.loaded_mochi then
	return
end
vim.g.loaded_mochi = true

if _G.Mochi == nil then
	require("mochi.global")
end

-- `:Mochi`, there without `setup()`. `mochi.cmd` loads the first time the
-- command runs or completes.
vim.api.nvim_create_user_command("Mochi", function(args)
	require("mochi.cmd").exec(args)
end, {
	bar = true,
	bang = true,
	nargs = "?",
	desc = "Mochi",
	complete = function(...)
		return require("mochi.cmd").complete(...)
	end,
})

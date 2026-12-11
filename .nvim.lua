local root = vim.fs.dirname(vim.fs.abspath(debug.getinfo(1, "S").source:sub(2)))
local justfile = vim.fs.joinpath(root, "justfile")

local function project_dir(dir)
	if dir and (dir == root or vim.startswith(dir, root .. "/")) and vim.fn.isdirectory(dir) == 1 then
		return dir
	end
end

local function run_recipe(recipe, args)
	local file_dir = vim.bo.buftype == "" and vim.fs.dirname(vim.api.nvim_buf_get_name(0))
	local cwd = project_dir(file_dir) or project_dir(vim.fn.getcwd()) or root
	if vim.fn.executable("just") ~= 1 then
		vim.notify("just is required to run competitive programming recipes", vim.log.levels.ERROR)
		return
	end

	local cmd = vim.list_extend({ "just", "--justfile", justfile, "--", recipe }, args)
	local focus = recipe == "run" or recipe == "add-test" or recipe == "commit-update"
	local buf = vim.api.nvim_create_buf(false, true)
	vim.bo[buf].bufhidden = "wipe"
	local height = math.min(math.floor(0.35 * vim.o.lines), 32)
	local win = vim.api.nvim_open_win(buf, focus, {
		split = "below",
		height = height,
	})
	vim.api.nvim_win_call(win, function()
		vim.wo.winbar = " %#Comment#▎%* %#Title#" .. recipe .. "%* %="
		vim.fn.jobstart(cmd, { cwd = cwd, term = true })
		if focus then
			vim.cmd.startinsert()
		end
	end)
end

vim.api.nvim_create_autocmd("FileType", {
	group = vim.api.nvim_create_augroup("CompetitiveProgramming", {}),
	pattern = "cpp",
	callback = function(event)
		if project_dir(vim.fs.dirname(vim.api.nvim_buf_get_name(event.buf))) then
			vim.bo[event.buf].makeprg = "just --justfile " .. vim.fn.shellescape(justfile, true) .. " -- test %:p:h:S"
			vim.bo[event.buf].errorformat = "%f:%l:%c: %m,%f:%l: %m"
		end
	end,
})

vim.api.nvim_create_user_command("Cp", function(opts)
	local recipe = table.remove(opts.fargs, 1)
	run_recipe(recipe, opts.fargs)
end, {
	nargs = "+",
	complete = function(lead, line, cursor)
		if not line:sub(1, cursor):match("%f[%w]Cp%s+%S*$") or vim.fn.executable("just") ~= 1 then
			return {}
		end
		local result = vim.system({ "just", "--justfile", justfile, "--summary" }, { cwd = root, text = true }):wait()
		if result.code ~= 0 then
			return {}
		end
		return vim.tbl_filter(function(recipe)
			return vim.startswith(recipe, lead)
		end, vim.split(vim.trim(result.stdout), "%s+", { trimempty = true }))
	end,
	desc = "Run a competitive programming recipe",
})

local recipes = {
	CpRun = "run",
	CpTest = "test",
	CpTestDebug = "test-debug",
	CpBench = "bench",
	CpStress = "stress",
	CpGenStress = "gen-stress",
	CpFmt = "fmt",
	CpLint = "lint",
	CpWatch = "watch",
	CpNew = "new",
}

for command, recipe in pairs(recipes) do
	vim.api.nvim_create_user_command(command, function(opts)
		run_recipe(recipe, opts.fargs)
	end, { nargs = recipe == "new" and "+" or "*" })
end

vim.keymap.set("n", "<leader>rr", "<cmd>CpRun<cr>", { desc = "CP run" })
vim.keymap.set("n", "<leader>rt", "<cmd>CpTest<cr>", { desc = "CP test" })
vim.keymap.set("n", "<leader>rd", "<cmd>CpTestDebug<cr>", { desc = "CP test debug" })
vim.keymap.set("n", "<leader>rb", "<cmd>CpBench<cr>", { desc = "CP bench" })
vim.keymap.set("n", "<leader>rs", "<cmd>CpStress<cr>", { desc = "CP stress" })
vim.keymap.set("n", "<leader>rw", "<cmd>CpWatch<cr>", { desc = "CP watch" })

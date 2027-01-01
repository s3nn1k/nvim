local git = require("core.git")
local namespace = vim.api.nvim_create_namespace("OilGitOverlay")

local phase_highlights = {
	Staged = "Added",
	Unstaged = "Changed",
	Untracked = "Added",
}

local kind_highlights = {
	Added = "Added",
	Modified = "Changed",
	Deleted = "Removed",
	Renamed = "DiffLine",
	Copied = "DiffLine",
	Typechange = "DiffLine",
	Unmerged = "Removed",
}

local function ignored_entries(dir)
	local set = {}
	local ok, out = pcall(vim.fn.system, {
		"git",
		"-C",
		dir,
		"ls-files",
		"--ignored",
		"--exclude-standard",
		"--others",
		"--directory",
	})
	if ok and vim.v.shell_error == 0 then
		for line in out:gmatch("[^\n]+") do
			set[line:gsub("/$", "")] = true
		end
	end
	return set
end

local function badge_chunks(change)
	local chunks = {}
	local function append(text, highlight)
		if #chunks > 0 then
			table.insert(chunks, { " ", "" })
		end
		table.insert(chunks, { text, highlight })
	end
	for _, phase in ipairs(change.phases) do
		append(phase, phase_highlights[phase])
	end
	for _, kind in ipairs(change.kinds) do
		append(kind, kind_highlights[kind])
	end
	if change.added > 0 then
		append("+" .. change.added, "DiffAdded")
	end
	if change.deleted > 0 then
		append("-" .. change.deleted, "DiffRemoved")
	end
	return chunks
end

local function draw(buf)
	if not vim.api.nvim_buf_is_valid(buf) then
		return
	end
	vim.api.nvim_buf_clear_namespace(buf, namespace, 0, -1)
	if vim.bo[buf].filetype ~= "oil" or not vim.b[buf].oil_git_overlay then
		return
	end
	local oil = require("oil")
	local dir = oil.get_current_dir(buf)
	if not dir then
		return
	end
	local ok, changes = pcall(git.changes, dir)
	if not ok then
		vim.notify(changes, vim.log.levels.WARN)
		return
	end
	if not changes then
		return
	end
	for lnum = 1, vim.api.nvim_buf_line_count(buf) do
		local entry = oil.get_entry_on_line(buf, lnum)
		local change = entry and changes[entry.name]
		if change then
			local chunks = badge_chunks(change)
			if #chunks > 0 then
				vim.api.nvim_buf_set_extmark(buf, namespace, lnum - 1, 0, {
					virt_lines = { chunks },
					virt_lines_above = true,
				})
			end
		end
	end
end

local function toggle_git_overlay()
	local buf = vim.api.nvim_get_current_buf()
	local diff = require("mini.diff")
	if vim.b[buf].oil_git_overlay then
		local data = diff.get_buf_data(buf)
		if data and data.overlay then
			diff.toggle_overlay(buf)
		end
		vim.api.nvim_buf_clear_namespace(buf, namespace, 0, -1)
		vim.b[buf].oil_git_overlay = false
		print("Git overlay: OFF")
		return
	end
	local dir = require("oil").get_current_dir(buf)
	if not dir or not git.inside_work_tree(dir) then
		print("Git overlay: not in git repository")
		return
	end
	if diff.get_buf_data(buf) == nil then
		diff.enable(buf)
	end
	local data = diff.get_buf_data(buf)
	if data == nil then
		vim.notify("Git overlay: unavailable", vim.log.levels.WARN)
		return
	end
	if not data.overlay then
		diff.toggle_overlay(buf)
	end
	vim.b[buf].oil_git_overlay = true
	print("Git overlay: ON")
	draw(buf)
end

return function()
	require("nvim-web-devicons").setup({ color_icons = false })

	require("oil").setup({
		columns = { "icon" },
		skip_confirm_for_simple_edits = true,
		view_options = {
			show_hidden = true,
			is_hidden_file = function(name, bufnr)
				if name == ".git" then
					return true
				end
				local set = vim.b[bufnr].oil_git_ignored
				if set == nil then
					local dir = require("oil").get_current_dir(bufnr)
					set = dir and ignored_entries(dir) or {}
					vim.b[bufnr].oil_git_ignored = set
				end
				return set[name] == true
			end,
		},

		-- Дефолтные мапы oil перекрывают наши глобальные (C-s :w, C-h/l окна);
		-- навигация наверх - <CR> по "../", остальное через :h oil-actions
		use_default_keymaps = false,
		keymaps = {
			["<CR>"] = "actions.select",
		},
	})

	local group = vim.api.nvim_create_augroup("OilGitOverlay", { clear = true })
	local function redraw_buffer(buf)
		if not buf or not vim.api.nvim_buf_is_valid(buf) then
			return
		end
		if vim.bo[buf].filetype ~= "oil" or not vim.b[buf].oil_git_overlay then
			return
		end
		vim.schedule(function()
			if vim.api.nvim_buf_is_valid(buf) then
				draw(buf)
			end
		end)
	end
	vim.api.nvim_create_autocmd("FileType", {
		group = group,
		pattern = "oil",
		callback = function(args)
			vim.keymap.set("n", "<leader>g", toggle_git_overlay, {
				buffer = args.buf,
				desc = "Toggle git overlay",
			})
		end,
	})
	vim.api.nvim_create_autocmd({ "BufEnter", "BufWritePost" }, {
		group = group,
		callback = function(args)
			redraw_buffer(args.buf)
		end,
	})
	vim.api.nvim_create_autocmd("User", {
		group = group,
		pattern = { "OilEnter", "OilMutationComplete" },
		callback = function(args)
			if args.pattern == "OilMutationComplete" then
				for _, buf in ipairs(vim.api.nvim_list_bufs()) do
					redraw_buffer(buf)
				end
				return
			end
			redraw_buffer(args.data and args.data.buf or args.buf)
		end,
	})

	vim.keymap.set("n", "<leader>e", function()
		if vim.bo.filetype == "oil" then
			require("oil").close()
		else
			require("oil").open()
		end
	end, { desc = "Toggle file explorer (parent directory)" })
end

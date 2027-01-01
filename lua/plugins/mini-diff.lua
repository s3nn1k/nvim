local git = require("core.git")

local function oil_directory(buf_id)
	if vim.bo[buf_id].filetype ~= "oil" then
		return nil
	end
	return require("oil").get_current_dir(buf_id)
end

local function file_info(buf_id)
	if vim.bo[buf_id].buftype ~= "" then
		return nil
	end
	local file = vim.api.nvim_buf_get_name(buf_id)
	if file == "" or vim.fn.isdirectory(file) == 1 then
		return nil
	end
	file = vim.uv.fs_realpath(file) or file
	local dir = vim.fs.dirname(file)
	if not git.inside_work_tree(dir) then
		return nil
	end
	return dir, vim.fs.basename(file)
end

local function reference_text(buf_id)
	local dir, name = file_info(buf_id)
	if not dir then
		return nil
	end
	local base = git.merge_base(dir)
	if not base then
		return nil
	end
	return git.output(dir, "show", base .. ":./" .. name) or ""
end

local function base_entries(dir, base)
	local output = git.output(dir, "ls-tree", "-z", base, "--", ".")
	if not output then
		error("git ls-tree failed in " .. dir)
	end
	local entries = {}
	for _, token in ipairs(git.nul_tokens(output)) do
		local mode, name = token:match("^(%S+)%s+%S+%s+%S+\t(.*)$")
		if mode then
			entries[name] = { is_directory = mode == "040000" }
		end
	end
	return entries
end

local function oil_entry_icon(icon_provider, entry_type, name, meta)
	if not icon_provider then
		return ""
	end
	if entry_type == "link" and meta then
		if meta.link then
			name = meta.link
		end
		if meta.link_stat then
			entry_type = meta.link_stat.type
		end
	end
	if meta and meta.display_name then
		name = meta.display_name
	end
	local icon = icon_provider(entry_type, name, nil)
	if not icon then
		return ""
	end
	return icon .. " "
end

local function natural_name(name)
	return (name:gsub("0*(%d+)", function(digits)
		return string.format("%03d%s", #digits, digits)
	end))
end

local function oil_entry_before(left, right)
	if left.is_directory ~= right.is_directory then
		return left.is_directory
	end
	return natural_name(left.name) < natural_name(right.name)
end

local function oil_reference_text(buf_id, dir)
	local base = git.merge_base(dir)
	if not base then
		return nil
	end
	local entries = base_entries(dir, base)
	local changes = git.changes(dir)
	if not changes then
		error("git changes failed in " .. dir)
	end
	local oil = require("oil")
	local icon_provider = require("oil.util").get_icon_provider()
	local buffer_lines = vim.api.nvim_buf_get_lines(buf_id, 0, -1, false)
	local matched = {}
	local present = {}
	local icon_width = 1
	for lnum, line in ipairs(buffer_lines) do
		local entry = oil.get_entry_on_line(buf_id, lnum)
		if entry then
			local icon = oil_entry_icon(icon_provider, entry.type, entry.name, entry.meta)
			icon_width = math.max(icon_width, vim.api.nvim_strwidth(icon))
			local in_base = entries[entry.name] ~= nil
			if entry.name == ".." or in_base or not changes[entry.name] then
				if in_base then
					present[entry.name] = true
				end
				table.insert(matched, {
					name = entry.name,
					is_directory = entry.name == ".." or entry.type == "directory",
					line = line,
				})
			end
		end
	end
	local missing = {}
	for name, entry in pairs(entries) do
		if not present[name] then
			local entry_type = entry.is_directory and "directory" or "file"
			local icon = oil_entry_icon(icon_provider, entry_type, name, nil)
			icon_width = math.max(icon_width, vim.api.nvim_strwidth(icon))
			table.insert(missing, { name = name, is_directory = entry.is_directory, icon = icon })
		end
	end
	table.sort(missing, oil_entry_before)
	local id_prefix = require("oil.cache").format_id(0)
	local lines = {}
	local missing_index = 1
	local function append_missing(entry)
		local icon = require("oil.util").pad_align(entry.icon, icon_width, "left")
		local display_name = entry.is_directory and (entry.name .. "/") or entry.name
		table.insert(lines, id_prefix .. " " .. icon .. " " .. display_name)
	end
	for _, matched_entry in ipairs(matched) do
		if matched_entry.name ~= ".." then
			while missing_index <= #missing and oil_entry_before(missing[missing_index], matched_entry) do
				append_missing(missing[missing_index])
				missing_index = missing_index + 1
			end
		end
		table.insert(lines, matched_entry.line)
	end
	while missing_index <= #missing do
		append_missing(missing[missing_index])
		missing_index = missing_index + 1
	end
	return table.concat(lines, "\n")
end

local groups = {}

local source = {
	name = "git-main",
	attach = function(buf_id)
		local is_oil = vim.bo[buf_id].filetype == "oil"
		if is_oil then
			local dir = oil_directory(buf_id)
			if not dir or not git.inside_work_tree(dir) or not git.merge_base(dir) then
				return false
			end
		elseif not file_info(buf_id) then
			return false
		end
		local function update()
			if not groups[buf_id] or not vim.api.nvim_buf_is_valid(buf_id) then
				return
			end
			local dir = oil_directory(buf_id)
			local text
			if dir then
				local ok, result = pcall(oil_reference_text, buf_id, dir)
				if ok then
					text = result
				else
					vim.notify(result, vim.log.levels.WARN)
					text = nil
				end
			else
				text = reference_text(buf_id)
			end
			require("mini.diff").set_ref_text(buf_id, text)
		end
		local group = vim.api.nvim_create_augroup("MiniDiffMain" .. buf_id, { clear = true })
		groups[buf_id] = group
		vim.api.nvim_create_autocmd({ "BufEnter", "BufWritePost" }, {
			group = group,
			buffer = buf_id,
			callback = update,
		})
		if is_oil then
			vim.api.nvim_create_autocmd("User", {
				group = group,
				pattern = { "OilEnter", "OilMutationComplete" },
				callback = function(args)
					if args.pattern == "OilEnter" and args.data and args.data.buf and args.data.buf ~= buf_id then
						return
					end
					update()
				end,
			})
		end
		update()
	end,
	detach = function(buf_id)
		local group = groups[buf_id]
		groups[buf_id] = nil
		if group then
			pcall(vim.api.nvim_del_augroup_by_id, group)
		end
	end,
}

return function()
	local diff = require("mini.diff")
	diff.setup({
		source = source,
		mappings = {
			apply = "",
			reset = "",
			textobject = "",
			goto_first = "",
			goto_prev = "",
			goto_next = "",
			goto_last = "",
		},
	})

	vim.keymap.set("n", "<leader>g", function()
		local buf_id = vim.api.nvim_get_current_buf()
		if diff.get_buf_data(buf_id) == nil then
			return
		end
		diff.toggle_overlay(buf_id)
		print("Git overlay: " .. (diff.get_buf_data(buf_id).overlay and "ON" or "OFF"))
	end, { desc = "Toggle git overlay against main" })
end

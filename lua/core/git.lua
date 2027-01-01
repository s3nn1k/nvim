local M = {}

local PHASES = { "Staged", "Unstaged", "Untracked" }
local KINDS = { "Added", "Modified", "Deleted", "Renamed", "Copied", "Typechange", "Unmerged" }
local KIND_BY_CODE = {
	A = "Added",
	M = "Modified",
	D = "Deleted",
	R = "Renamed",
	C = "Copied",
	T = "Typechange",
	U = "Unmerged",
}

function M.output(cwd, ...)
	local result = vim.system({ "git", "-C", cwd, ... }, { text = true }):wait()
	return result.code == 0 and result.stdout or nil
end

local function candidates(cwd)
	local refs = { "main", "master" }
	local remote_head = M.output(cwd, "symbolic-ref", "--quiet", "--short", "refs/remotes/origin/HEAD")
	if remote_head then
		table.insert(refs, vim.trim(remote_head))
	end
	return vim.list_extend(refs, { "origin/main", "origin/master", "HEAD" })
end

function M.merge_base(cwd)
	for _, ref in ipairs(candidates(cwd)) do
		local base = M.output(cwd, "merge-base", ref, "HEAD")
		if base then
			return vim.trim(base)
		end
	end
end

function M.nul_tokens(output)
	local tokens = {}
	local start = 1
	while true do
		local stop = output:find("\0", start, true)
		if not stop then
			if start <= #output then
				table.insert(tokens, output:sub(start))
			end
			return tokens
		end
		table.insert(tokens, output:sub(start, stop - 1))
		start = stop + 1
	end
end

function M.inside_work_tree(dir)
	local output = M.output(dir, "rev-parse", "--is-inside-work-tree")
	return output ~= nil and vim.trim(output) == "true"
end

local function real_path(path)
	local resolved = vim.uv.fs_realpath(path) or vim.fs.normalize(path)
	return resolved:gsub("/+$", "")
end

local function directory_prefix(directory, root)
	local directory_path = real_path(directory)
	local root_path = real_path(root)
	if directory_path == root_path then
		return ""
	end
	local parent = root_path .. "/"
	if directory_path:sub(1, #parent) ~= parent then
		return nil
	end
	return directory_path:sub(#parent + 1) .. "/"
end

local function relative_to_directory(prefix, path)
	if path == nil or path == "" then
		return nil
	end
	if prefix == "" then
		return path
	end
	if path:sub(1, #prefix) ~= prefix then
		return nil
	end
	return path:sub(#prefix + 1)
end

local function direct_child_name(relative_path)
	if relative_path == nil then
		return nil
	end
	return relative_path:match("^([^/]+)")
end

local function record_for(records, name)
	local record = records[name]
	if not record then
		record = { phase_set = {}, kind_set = {}, added = 0, deleted = 0 }
		records[name] = record
	end
	return record
end

local function add_kind(record, code)
	local kind = KIND_BY_CODE[code]
	if kind then
		record.kind_set[kind] = true
	end
end

local function ordered_values(set, order)
	local values = {}
	for _, value in ipairs(order) do
		if set[value] then
			table.insert(values, value)
		end
	end
	return values
end

local function file_line_count(path)
	local fd = vim.uv.fs_open(path, "r", 438)
	if not fd then
		error("cannot open " .. path)
	end
	local stat = vim.uv.fs_fstat(fd)
	if not stat or stat.size == 0 then
		vim.uv.fs_close(fd)
		return 0
	end
	local content = vim.uv.fs_read(fd, stat.size, 0)
	vim.uv.fs_close(fd)
	if not content or content:find("\0", 1, true) then
		return 0
	end
	local count = 0
	for _ in content:gmatch("\n") do
		count = count + 1
	end
	if content:sub(-1) ~= "\n" then
		count = count + 1
	end
	return count
end

local function apply_status(records, directory, prefix)
	local output = M.output(directory, "status", "--porcelain=v1", "-z", "--untracked-files=all")
	if not output then
		error("git status failed in " .. directory)
	end
	local tokens = M.nul_tokens(output)
	local index = 1
	while index <= #tokens do
		local token = tokens[index]
		index = index + 1
		if token ~= "" then
			local x = token:sub(1, 1)
			local y = token:sub(2, 2)
			local path = token:sub(4)
			if x == "R" or x == "C" or y == "R" or y == "C" then
				index = index + 1
			end
			if x == "?" and y == "?" then
				local relative = relative_to_directory(prefix, path)
				local name = direct_child_name(relative)
				if name then
					local record = record_for(records, name)
					record.phase_set.Untracked = true
					record.added = record.added + file_line_count(vim.fs.joinpath(directory, relative))
				end
			elseif not (x == "!" and y == "!") then
				local relative = relative_to_directory(prefix, path)
				local name = direct_child_name(relative)
				if name then
					local record = record_for(records, name)
					if x ~= " " then
						record.phase_set.Staged = true
						add_kind(record, x)
					end
					if y ~= " " then
						record.phase_set.Unstaged = true
						add_kind(record, y)
					end
				end
			end
		end
	end
end

local function apply_name_status(records, directory, prefix, base)
	local output = M.output(directory, "diff", "--name-status", "-z", base, "--", ".")
	if not output then
		error("git diff --name-status failed in " .. directory)
	end
	local tokens = M.nul_tokens(output)
	local index = 1
	while index <= #tokens do
		local status = tokens[index]
		index = index + 1
		if status ~= "" then
			local code = status:sub(1, 1)
			local path
			if code == "R" or code == "C" then
				index = index + 1
				path = tokens[index]
				index = index + 1
			else
				path = tokens[index]
				index = index + 1
			end
			local relative = relative_to_directory(prefix, path)
			local name = direct_child_name(relative)
			if name then
				add_kind(record_for(records, name), code)
			end
		end
	end
end

local function apply_numstat(records, directory, prefix, base)
	local output = M.output(directory, "diff", "--numstat", "-z", base, "--", ".")
	if not output then
		error("git diff --numstat failed in " .. directory)
	end
	local tokens = M.nul_tokens(output)
	local index = 1
	while index <= #tokens do
		local token = tokens[index]
		index = index + 1
		if token ~= "" then
			local added_text, deleted_text, path = token:match("^([^\t]*)\t([^\t]*)\t(.*)$")
			if added_text then
				if path == "" then
					path = tokens[index + 1]
					index = index + 2
				end
				local relative = relative_to_directory(prefix, path)
				local name = direct_child_name(relative)
				if name then
					local record = record_for(records, name)
					record.added = record.added + (tonumber(added_text) or 0)
					record.deleted = record.deleted + (tonumber(deleted_text) or 0)
				end
			end
		end
	end
end

function M.changes(directory)
	local root = M.output(directory, "rev-parse", "--show-toplevel")
	if not root then
		return nil
	end
	root = vim.trim(root)
	if root == "" then
		return nil
	end
	local prefix = directory_prefix(directory, root)
	if not prefix then
		return nil
	end
	local directory_path = real_path(directory)
	local records = {}
	apply_status(records, directory_path, prefix)
	local base = M.merge_base(directory)
	if base then
		apply_name_status(records, directory_path, prefix, base)
		apply_numstat(records, directory_path, prefix, base)
	end
	local changes = {}
	for name, record in pairs(records) do
		local phases = ordered_values(record.phase_set, PHASES)
		local kinds = ordered_values(record.kind_set, KINDS)
		if #phases > 0 or #kinds > 0 or record.added > 0 or record.deleted > 0 then
			changes[name] = {
				phases = phases,
				kinds = kinds,
				added = record.added,
				deleted = record.deleted,
			}
		end
	end
	return changes
end

return M

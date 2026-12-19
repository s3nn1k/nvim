local M = {}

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

return M

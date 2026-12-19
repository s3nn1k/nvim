local M = {}

function M.output(cwd, ...)
	local result = vim.system({ "git", "-C", cwd, ... }, { text = true }):wait()
	return result.code == 0 and result.stdout or nil
end

function M.merge_base(cwd)
	local base = M.output(cwd, "merge-base", "main", "HEAD")
	return base and vim.trim(base) or nil
end

return M

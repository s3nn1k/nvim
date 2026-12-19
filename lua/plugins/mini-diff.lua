local function git(dir, ...)
	local result = vim.system({ "git", "-C", dir, ... }, { text = true }):wait()
	return result.code == 0 and result.stdout or nil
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
	local inside = git(dir, "rev-parse", "--is-inside-work-tree")
	if not inside or vim.trim(inside) ~= "true" then
		return nil
	end
	return dir, vim.fs.basename(file)
end

local function reference_text(buf_id)
	local dir, name = file_info(buf_id)
	if not dir then
		return nil
	end
	local base = git(dir, "merge-base", "main", "HEAD")
	if not base then
		return nil
	end
	return git(dir, "show", vim.trim(base) .. ":./" .. name) or ""
end

local groups = {}

local source = {
	name = "git-main",
	attach = function(buf_id)
		if not file_info(buf_id) then
			return false
		end
		local function update()
			if not groups[buf_id] or not vim.api.nvim_buf_is_valid(buf_id) then
				return
			end
			require("mini.diff").set_ref_text(buf_id, reference_text(buf_id))
		end
		local group = vim.api.nvim_create_augroup("MiniDiffMain" .. buf_id, { clear = true })
		groups[buf_id] = group
		vim.api.nvim_create_autocmd({ "BufEnter", "BufWritePost" }, {
			group = group,
			buffer = buf_id,
			callback = update,
		})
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
		mappings = { apply = "", reset = "", textobject = "" },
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

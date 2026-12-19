local git = require("core.git")

local function find_changed(root, base)
	local command = string.format(
		"git -c core.quotePath=false diff --name-only --diff-filter=ACMRT %s; git -c core.quotePath=false ls-files --others --exclude-standard",
		vim.fn.shellescape(base)
	)
	require("telescope.builtin").find_files({
		cwd = root,
		find_command = { "sh", "-c", command },
	})
end

return function()
	local actions = require("telescope.actions")
	local actions_set = require("telescope.actions.set")

	local function jump_up(prompt_bufnr)
		actions_set.shift_selection(prompt_bufnr, -5)
	end

	local function jump_down(prompt_bufnr)
		actions_set.shift_selection(prompt_bufnr, 5)
	end

	require("telescope").setup({
		defaults = {
			layout_strategy = "flex",
			layout_config = {
				horizontal = {
					height = 0.95,
					width = 0.95,
					preview_width = 0.6,
					preview_cutoff = 80,
				},
				vertical = {
					width = 0.95,
					height = 0.95,
					preview_height = 0.6,
					preview_cutoff = 40,
				},
				flex = {
					flip_columns = 120,
					flip_lines = 20,
				},
			},
			path_display = { "filename_first" },
			mappings = {
				i = {
					["<esc>"] = actions.close,
					["<Down>"] = actions.move_selection_next,
					["<Up>"] = actions.move_selection_previous,
					["<CR>"] = actions.select_default,
					["<C-k>"] = actions.preview_scrolling_up,
					["<C-j>"] = actions.preview_scrolling_down,
					["<C-h>"] = actions.preview_scrolling_left,
					["<C-l>"] = actions.preview_scrolling_right,
					["<C-u>"] = jump_up,
					["<C-d>"] = jump_down,

					["<C-n>"] = false,
					["<C-p>"] = false,
					["<Tab>"] = false,
					["<S-Tab>"] = false,
					["j"] = false,
					["k"] = false,
					["H"] = false,
					["M"] = false,
					["L"] = false,
					["gg"] = false,
					["G"] = false,
					["<C-x>"] = false,
					["<C-v>"] = false,
					["<C-f>"] = false,
					["<C-t>"] = false,
					["<M-f>"] = false,
					["<M-k>"] = false,
					["<C-/>"] = false,
					["?"] = false,
					["<C-c>"] = false,
					["<C-q>"] = false,
					["<M-q>"] = false,
					["<C-r><C-w>"] = false,
					["<C-r><C-a>"] = false,
					["<C-r><C-f>"] = false,
					["<C-r><C-l>"] = false,
				},
			},
			file_ignore_patterns = {
				"^%.git/",
				"/%.git/",
			},
		},
	})

	vim.keymap.set("n", "<leader>ff", function()
		require("telescope.builtin").find_files({ cwd = vim.fs.root(0, ".git") })
	end, { desc = "Find files (project root)" })
	vim.keymap.set("n", "<leader>fs", function()
		require("telescope.builtin").live_grep({ cwd = vim.fs.root(0, ".git") })
	end, { desc = "Live grep (project root)" })
	vim.keymap.set({ "n", "v" }, "<leader>fw", function()
		require("telescope.builtin").grep_string({ cwd = vim.fs.root(0, ".git") })
	end, { desc = "Grep word (project root)" })
	vim.keymap.set("n", "<leader>fb", function()
		require("telescope.builtin").buffers()
	end, { desc = "Open buffers" })
	vim.keymap.set("n", "<leader>fg", function()
		local root = vim.fs.root(0, ".git")
		local base = root and git.merge_base(root)
		if not base then
			vim.notify("No git repo or main branch", vim.log.levels.WARN)
			return
		end
		find_changed(root, base)
	end, { desc = "Find changed files against main" })

	vim.api.nvim_create_autocmd("LspAttach", {
		group = vim.api.nvim_create_augroup("telescope-lsp", { clear = true }),
		callback = function(event)
			local function lsp_picker(picker)
				return function()
					require("telescope.builtin")[picker]({ reuse_win = true })
				end
			end

			local function opts(desc)
				return { buffer = event.buf, silent = true, desc = desc }
			end

			vim.keymap.set("n", "gd", lsp_picker("lsp_definitions"), opts("LSP definitions"))
			vim.keymap.set("n", "grr", lsp_picker("lsp_references"), opts("LSP references"))
			vim.keymap.set("n", "gri", lsp_picker("lsp_implementations"), opts("LSP implementations"))
		end,
	})
end

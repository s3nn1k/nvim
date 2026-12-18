return function()
	require("sqlrun").setup({
		timeout_ms = 60000,
		result_keymaps = { close = "q", save = "<C-s>" },
	})

	vim.api.nvim_create_autocmd("FileType", {
		pattern = "sql",
		callback = function(event)
			vim.keymap.set({ "n", "v" }, "<leader>x", function()
				require("sqlrun").run()
			end, { buffer = event.buf, desc = "sqlrun: execute SQL" })
		end,
	})
end

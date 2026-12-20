return function()
	require("psqlrun").setup({
		timeout_ms = 60000,
		result_keymaps = { close = "q", save = "<C-s>" },
	})

	vim.api.nvim_create_autocmd("FileType", {
		pattern = "sql",
		callback = function(event)
			vim.keymap.set("n", "<leader>X", function()
				require("psqlrun").run_file()
			end, { buffer = event.buf, desc = "psqlrun: execute SQL file" })
			vim.keymap.set("v", "<leader>x", function()
				require("psqlrun").run_selection()
			end, { buffer = event.buf, desc = "psqlrun: execute SQL selection" })
		end,
	})
end

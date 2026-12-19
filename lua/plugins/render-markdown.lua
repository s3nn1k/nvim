return function()
	require("render-markdown").setup({
		preset = "obsidian",
		sign = { enabled = false },
		completions = { lsp = { enabled = true } },
	})

	vim.api.nvim_create_autocmd("FileType", {
		pattern = "markdown",
		callback = function(event)
			vim.keymap.set("n", "<leader>r", function()
				local render_markdown = require("render-markdown")
				render_markdown.buf_toggle()
				print("Render: " .. (render_markdown.get(vim.api.nvim_get_current_buf()) and "ON" or "OFF"))
			end, { buffer = event.buf, desc = "Toggle markdown render" })
		end,
	})
end

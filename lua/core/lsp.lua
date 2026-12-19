vim.lsp.enable({ "gopls", "luals", "pyright", "tsc", "bashls" })

vim.diagnostic.config({
	signs = {
		text = {
			[vim.diagnostic.severity.ERROR] = "",
			[vim.diagnostic.severity.WARN] = "",
			[vim.diagnostic.severity.INFO] = "",
			[vim.diagnostic.severity.HINT] = "󰌵",
		},
	},
	virtual_text = false,
	underline = false,
})

vim.api.nvim_create_autocmd("LspAttach", {
	group = vim.api.nvim_create_augroup("lsp-attach", { clear = true }),
	callback = function(ev)
		vim.keymap.set("n", "<leader>h", vim.diagnostic.open_float, {
			buffer = ev.buf,
			silent = true,
			desc = "Line diagnostics",
		})
	end,
})

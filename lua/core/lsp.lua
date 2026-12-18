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

vim.keymap.set("n", "<leader>d", vim.diagnostic.setqflist, {
	silent = true,
	desc = "Diagnostics to quickfix",
})

vim.api.nvim_create_autocmd("LspAttach", {
	group = vim.api.nvim_create_augroup("lsp-attach", { clear = true }),
	callback = function(ev)
		local client = vim.lsp.get_client_by_id(ev.data.client_id)
		if client and client:supports_method("textDocument/completion") then
			vim.lsp.completion.enable(true, client.id, ev.buf, { autotrigger = true })
		end

		vim.keymap.set("n", "<leader>h", vim.diagnostic.open_float, {
			buffer = ev.buf,
			silent = true,
			desc = "Line diagnostics",
		})
	end,
})

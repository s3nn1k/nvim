return function()
	require("blink.cmp").setup({
		keymap = {
			preset = "none",
			["<Tab>"] = { "select_and_accept", "snippet_forward", "fallback" },
			["<S-Tab>"] = { "snippet_backward", "fallback" },
			["<C-e>"] = { "cancel", "fallback" },

			["<C-n>"] = { "select_next", "fallback_to_mappings" },
			["<C-p>"] = { "select_prev", "fallback_to_mappings" },

			["<Down>"] = { "select_next", "fallback" },
			["<Up>"] = { "select_prev", "fallback" },

			["<C-k>"] = { "show_documentation", "hide_documentation", "fallback" },
			["<C-s>"] = { "show_signature", "hide_signature", "fallback" },
		},

		completion = {
			documentation = { auto_show = false },
			ghost_text = { enabled = true },
			list = { selection = { preselect = true, auto_insert = false } },
		},

		sources = { default = { "lsp", "buffer", "path" } },
		snippets = { preset = "default" },
		fuzzy = { implementation = "lua" },
		signature = { enabled = true },
		term = { enabled = false },

		cmdline = {
			enabled = true,
			sources = { "buffer", "cmdline", "path" },
			keymap = {
				preset = "none",
				["<Tab>"] = { "select_and_accept", "fallback" },
				["<C-e>"] = { "cancel", "fallback" },

				["<C-n>"] = { "select_next", "fallback" },
				["<C-p>"] = { "select_prev", "fallback" },

				["<Right>"] = { "select_next", "fallback" },
				["<Left>"] = { "select_prev", "fallback" },
			},
			completion = {
				menu = {
					auto_show = function()
						return vim.tbl_contains({ ":", "/", "?" }, vim.fn.getcmdtype())
					end,
				},
				ghost_text = { enabled = true },
			},
		},
	})
end

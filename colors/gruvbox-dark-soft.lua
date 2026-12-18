vim.cmd("highlight clear")
if vim.fn.exists("syntax_on") then
	vim.cmd("syntax reset")
end
vim.o.background = "dark"
vim.g.colors_name = "gruvbox-dark-soft"

local modules = {
	"editor",
	"syntax",
	"treesitter",
	"lsp",
	"git",
	"plugins",
}

local groups = {}
for _, module in ipairs(modules) do
	for name, spec in pairs(require("gruvbox-dark-soft." .. module)) do
		groups[name] = spec
	end
end
for name, spec in pairs(groups) do
	vim.api.nvim_set_hl(0, name, spec)
end

local palette = require("gruvbox-dark-soft.palette")
for index, color in ipairs(palette.terminal) do
	vim.g["terminal_color_" .. (index - 1)] = color
end

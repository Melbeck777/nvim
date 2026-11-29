-- plugins/render-markdown.lua
-- Markdown をバッファ内で描画する（表の罫線・列揃え、見出し、コードブロックなど）。docs/adr/0003
-- 表が折り返されて崩れるときは <leader>mw で wrap を切る。
return {
	"MeanderingProgrammer/render-markdown.nvim",
	dependencies = { "nvim-treesitter/nvim-treesitter" },
	ft = { "markdown" },
	cmd = { "RenderMarkdown" },
	opts = {
		file_types = { "markdown" },
	},
	keys = {
		{ "<leader>mp", "<cmd>RenderMarkdown toggle<cr>", ft = "markdown", desc = "Markdown 描画の切り替え" },
		{
			"<leader>mw",
			function()
				vim.wo.wrap = not vim.wo.wrap
				vim.notify("wrap: " .. (vim.wo.wrap and "ON" or "OFF"))
			end,
			ft = "markdown",
			desc = "折り返し（wrap）の切り替え",
		},
	},
}

-- plugins/render-markdown.lua
-- Markdown をバッファ内で描画する（表の罫線・列揃え、見出し、コードブロックなど）。docs/adr/0003
-- ウィンドウより広い表は、セルの中で折り返して罫線をそろえる（pipe_table.wrap）。docs/adr/0011
-- セル内折り返しはウィンドウの wrap の ON / OFF に関係なく働く。<leader>mw の wrap 切り替えは表以外の文章の折り返し用。
return {
	"MeanderingProgrammer/render-markdown.nvim",
	dependencies = { "nvim-treesitter/nvim-treesitter" },
	ft = { "markdown" },
	cmd = { "RenderMarkdown" },
	opts = {
		file_types = { "markdown" },
		pipe_table = {
			-- 幅の広い表はセル単位で折り返す（ウィンドウの wrap の ON / OFF に関係なく働く）
			wrap = true,
			-- 行の間の横線は引かない（table-cell-wrap Q4）
			grid = false,
		},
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

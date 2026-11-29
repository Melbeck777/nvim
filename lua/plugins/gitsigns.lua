-- lua/plugins/git.lua
return {
	-- gitsigns（行ごとの差分/ブレイム/ステージ等）
	{
		"lewis6991/gitsigns.nvim",
		event = { "BufReadPre", "BufNewFile" },
		opts = {
			signs = {
				add = { text = "│" },
				change = { text = "│" },
				delete = { text = "_" },
				topdelete = { text = "‾" },
				changedelete = { text = "~" },
			},
			current_line_blame = false,
			-- ]c / [c・<Space>gl・<Space>gm（docs/adr/0007）
			on_attach = function(bufnr)
				require("config.git_hunk").attach(bufnr)
			end,
		},
	},
	{
		"f-person/git-blame.nvim",
		event = { "BufReadPre", "BufNewFile" },
		init = function()
			-- 必要時だけトグルして使うのが快適
			vim.g.gitblame_enabled = 0
		end,
		keys = {
			{ "<leader>gb", "<cmd>GitBlameToggle<cr>", desc = "Git blame toggle" },
		},
	},
}

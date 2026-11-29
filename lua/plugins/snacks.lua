-- plugins/snacks.lua
-- snacks.nvim は image モジュールだけ使う（他のモジュールは有効にしない）。docs/adr/0004
-- Markdown の画像リンクにカーソルを置くと、その画像を浮動ウィンドウで表示する。
-- WezTerm は kitty graphics の Unicode プレースホルダに未対応で inline 表示ができないため float にする。
-- PNG 以外（jpg など）の表示には ImageMagick が必要（brew install imagemagick）。
return {
	"folke/snacks.nvim",
	priority = 1000,
	lazy = false,
	opts = {
		image = {
			enabled = true,
			doc = {
				enabled = true,
				inline = false,
				float = true,
			},
		},
	},
}

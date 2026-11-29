-- plugins/snacks.lua
-- snacks.nvim は image モジュールだけ使う（他のモジュールは有効にしない）。docs/adr/0004
-- Markdown の画像リンクにカーソルを置くと、その画像を浮動ウィンドウで表示する。
-- WezTerm は kitty graphics の Unicode プレースホルダに未対応で inline 表示ができないため float にする。
-- PNG のみ表示する。ImageMagick は入れない方針（docs/adr/0004）。snacks は PNG でも identify を呼ぶので、
-- 画像の裏にエラー文が出るが画像に隠れて実害はない。JPG など PNG 以外は表示されない。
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

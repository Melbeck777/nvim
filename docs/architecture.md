# Architecture

Neovim の個人設定。プラグイン管理は lazy.nvim。

```
init.lua              オプション設定。最後に config.lazy と config.keymap を読み込む
lua/config/lazy.lua   lazy.nvim のブートストラップ。lua/plugins/ を import する
lua/config/keymap.lua キーマップ・FileType ごとの設定
lua/config/*.lua      プラグインに依存しない自作機能・プラグインの詳細設定
lua/plugins/*.lua     1 ファイル 1 プラグインの lazy.nvim spec
spec/*_spec.lua       自作 Lua のテスト（nvim -l で実行）
docs/adr/             設計判断の記録
```

## 自作機能

| モジュール | 役割 |
| --- | --- |
| config.grep_in | パス正規表現で絞ってから本文検索（:GrepIn / :GrepQf） |
| config.table_comment | Markdown の表に行コメント・セルコメントを書く（ADR-0001, ADR-0002） |
| config.git_hunk | gitsigns の on_attach から呼ばれ、変更箇所への移動 `]c`/`[c`・全体一覧 `<Space>gl`・比較対象トグル `<Space>gm` を設定（ADR-0007） |
| config.root_path | 各ウィンドウの winbar に開いているディレクトリ名（getcwd の末尾）を出す。`nvim <dir>` 起動時はそこへ :cd。起動引数を oil より先に読むため init.lua で lazy より前に setup（ADR-0008） |
| config.drawio | .drawio / .drawio.svg を draw.io デスクトップ CLI で PNG にし、snacks.nvim の image で図として表示（ADR-0005, ADR-0006）。図は元バッファではなく `drawio://` のスクラッチバッファに出す（snacks が貼ったバッファの行を消すため）。タブライン表示時に snacks が画像を 1 行上に置く問題を、ビューアに限って `render_fallback` をラップして補正している。また snacks はバッファがウィンドウから外れても端末の画像を消さないので、XML への切り替え時・BufWinLeave で placement を明示的に clean する |

## Markdown の表示

| プラグイン | 役割 |
| --- | --- |
| render-markdown.nvim | バッファ内で表（罫線・列揃え）・見出しなどを描画。幅の広い表はセル内で折り返す（`pipe_table.wrap`、ADR-0011）。`<leader>mp` で描画切り替え、`<leader>mw` で wrap 切り替え（ADR-0003） |
| snacks.nvim（image のみ） | カーソル位置の画像リンクを浮動ウィンドウで表示（ADR-0004） |
| markdown-preview.nvim | ブラウザでのプレビュー（予備。`:MarkdownPreview`） |

# ADR-0003: Markdown のプレビューはバッファ内描画（render-markdown.nvim）にし、折り返しはキーで切り替える

- ステータス: 承認
- 日付: 2026-11-28

## コンテキスト

Markdown の表が Neovim では折り返されて見づらく、表を見るためだけにブラウザのプレビュー（markdown-preview.nvim）を開いていた。
ブラウザを開かずに Neovim の中で表を崩さず見たい。検討した選択肢:

- (a) バッファそのものを描画し直す（render-markdown.nvim で表を罫線・列揃えで描画）
- (b) 別 pane / 分割に整形結果を出す（ターミナル向け Markdown ビューア）
- (c) 両方

表が崩れる直接の原因は `wrap`（既定 ON）による表の行の折り返し。`wrap` はウィンドウ単位の設定なので「表の行だけ折り返さない」は標準ではできない。折り返しの扱いの選択肢:

- 常に `nowrap` / キーで切り替え / カーソルが表の中にいる間だけ自動で `nowrap`

なお render-markdown.nvim はすでに hurl.nvim の依存として `ft = markdown` で読み込まれていた（設定は hurl.lua の中）。

## 決定

**render-markdown.nvim によるバッファ内描画をプレビューの主手段にし、`wrap` は既定 ON のまま `<leader>mw` で切り替える。**

- render-markdown.nvim の設定は専用の `lua/plugins/render-markdown.lua` に移し、hurl.lua からは依存名だけにする
- `<leader>mp` を render-markdown の描画切り替え（`:RenderMarkdown toggle`）に割り当てる
- `<leader>mw` で現在のウィンドウの `wrap` を切り替える（Markdown バッファのみ）
- 既存の markdown-preview.nvim（ブラウザ）は予備として残す。ただし `<leader>mp` は外し、コマンド（`:MarkdownPreview`）と `<leader>ms` / `<leader>mt` で使う

## 理由

- 編集しながらその場で見られ、別ウィンドウを行き来しなくてよい。追加の外部ツールも要らない
- (b) はターミナル用ビューアが表の横スクロールや画像に強くなく、別に開く手間が残る。(a) が気に入らなければ (b) を検討する（ユーザ回答）
- 折り返しは普段の文章では欲しいので常時 `nowrap` にはしない。自動切り替えより、必要なときに自分で切り替える方を選んだ（ユーザ回答）
- ブラウザ版はユーザがいつもコマンドから開いているので、`<leader>mp` を新しい方に譲っても困らない

## 結果

- 表を見るときは `<leader>mw` で折り返しを切る必要がある
- render-markdown.nvim は表の内容を書き換えず extmark で描画するだけなので、表コメント機能（ADR-0001, ADR-0002）とはぶつからない
- (b) 別 pane のプレビューは今回入れない

# ADR-0002: 表コメント機能は自作 Lua で実装し、整形は vim-table-mode に任せる

- ステータス: 承認
- 日付: 2026-11-28

## コンテキスト

ADR-0001 の操作を実現する手段が必要。選択肢:

- 既存プラグイン（vim-table-mode、render-markdown.nvim 等）だけで済ませる
- 自作 Lua（`lua/config/table_comment.lua`）で書く

## 決定

**`lua/config/table_comment.lua` に自作し、書き込み後の整形は導入済みの vim-table-mode の `:TableModeRealign` を呼ぶ。**

- 表の解析・列の追加/削除・セルの書き換えは文字列処理の純粋関数にしてテスト可能にする
- `:TableModeRealign` が無い環境では整形せずに書き込みだけ行う

## 理由

- 既存プラグインに「見出し名で列を探して行コメントを書く／空列を消す」操作は無い。vim-table-mode はセル移動・整形・列削除はあるが、列名を指定した書き込みは無い
- 整形（全角文字を含む幅合わせ）は vim-table-mode が既に担っており、自前で再実装しない

## 結果

- vim-table-mode に依存する（無くても動くが整形されない）
- テストは nvim -l で純粋関数を検証する（docs/testRule.md）

# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## このリポジトリについて

Neovim の個人設定リポジトリ（Lua）。ビルド・テスト・CI はなく、成果物は Neovim 起動時に読み込まれる設定そのもの。Windows / macOS / Linux の 3 環境で同じ設定を共有する前提で書かれている（`init.lua` 冒頭で `is_win` / `is_mac` / `is_linux` を判定）。

## 動作確認の方法

テストランナーは無い。変更の検証はすべて Neovim を実際に起動して行う。

```sh
nvim --headless "+qa"          # 設定の読み込みエラーの有無だけを確認
nvim --headless "+Lazy! sync" +qa  # プラグインの同期
nvim -c "checkhealth"          # denops / treesitter / LSP の状態確認
stylua .                       # Lua のフォーマット（conform でも保存時に走る）
```

Neovim 内では `:Lazy`（プラグイン管理）、`:Mason`（LSP/ツール管理）、`:messages`（起動時エラー）を使う。

## 構成の考え方

読み込み順は `init.lua` → `require("config.lazy")` → `require("config.keymap")`。

- **`init.lua`** — グローバルオプションのみ。leader は `\`。`s` は normal/visual で `<Nop>` に潰してある（`vim-sandwich` 用）。日本語ファイル向けに `fileencodings` を並べ、判定が外れた時のために `:Enc <encoding>` ユーザーコマンドを定義している。
- **`lua/config/lazy.lua`** — lazy.nvim のブートストラップと `{ import = "plugins" }`。`lua/plugins/*.lua` は**自動で全部読み込まれる**ので、プラグインを追加する時はファイルを置くだけでよく、どこかに登録を書き足す必要はない。
- **`lua/plugins/*.lua`** — 1 プラグイン 1 ファイル。lazy.nvim の spec テーブルを `return` する。
- **`lua/config/*.lua`** — 設定が大きいプラグイン用の `M.opts()` / `M.setup()` を持つモジュール。plugin spec 側から `require("config.xxx")` で呼ぶ（telescope, oil, ddc がこの形）。**設定が長くなる場合はこの分離パターンに従うこと。**
- **`lua/config/keymap.lua`** — キーマップの集約先。ただしプラグイン固有のキーは spec の `keys = {}` に書かれているものもあるので（hurl, oil, markdown-preview）、キーの重複を調べる時は両方を見る必要がある。

## 押さえておくべき点

- **補完は nvim-cmp ではなく ddc.vim**（denops ベース）。`lua/config/ddc.lua` が本体で、LSP との橋渡しは `ddc-nvim-lsp-setup` が行う。LSP の `capabilities` も `lspconfig.lua` でここから取得している。補完まわりを触る時は cmp 系の API を使わないこと。README の "Completion" 節は nvim-cmp 時代の記述が残っており**古い**。
- **denops 依存が複数ある**（ddc, vim-kensaku, fuzzy-motion）。Deno が必要。
- **treesitter は `branch = "main"`** の新 API を使っており、`require("nvim-treesitter").install({...})` と自前の `FileType` autocmd で highlight を有効化している。旧来の `require("nvim-treesitter.configs").setup({ highlight = ... })` の書き方は使えない。
- **telescope の除外リストは `lua/config/telescope.lua` に一元化**されている。`ignore_dirs` / `ignore_files` / `ignore_exts` を編集すれば `find_files`・`live_grep`・`grep_string`、および `config.grep_in` すべてに反映される（`M.rg_globs()` として公開）。`--no-ignore --hidden` を使う方針なので、.gitignore された物も検索対象に入る（除外はこのリストが担当）。
- **`lua/config/grep_in.lua`** — `:GrepIn {パス正規表現}` / `:GrepQf {パス正規表現} {本文正規表現}` を提供する自作機能。`rg --files` の出力を `rg <正規表現>` に stdin で流してパスを絞り、その集合だけを本文検索する（rg の `-g` は glob 専用でパス正規表現が書けないため）。`init.lua` から `setup()` を呼んで登録している。プラグインではないので `lua/plugins/` には置かない。キーは `<Space>fm` / `<Space>fM`（コマンドラインを開いた状態で止めるため `silent` を付けてはいけない）。仕様は `task/find-file-with-sentence.md`。
- **`lazy-lock.json` は `.gitignore` の `*.json` によって追跡されていない。** プラグインのバージョンは環境ごとにバラバラになる前提。
- **フォーマットは保存時に自動実行**（`conform.lua` の `BufWritePre`）。Lua は stylua（タブインデント）だが、既存ファイルにはスペース 4 のものも混在している。編集時は周囲のスタイルに合わせる。

## 既知の壊れているコード

以下は実質デッドコードで、触る場合は修正が必要:

- `lua/config/keymap.lua` 末尾の `if ok_pairs and ok then` ブロック — 未定義の `ok` / `autolist` を参照し、`map.set` も誤り。条件が常に false のため実害は出ていないが、autolist と autopairs の `<CR>` 連携は動いていない。
- `lua/plugins/lspconfig.lua` の `LspAttach` 内 `require("keymap")` — 正しくは `config.keymap`。実際の LSP キーマップは `lua/config/keymap.lua` の `LspAttach` autocmd が設定しているので機能自体は動く。

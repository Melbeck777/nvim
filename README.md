# Nvim

## Strucutre of direcotry

```
│  init.lua <- Setting except keymap, load lazy.lua and kymap.lua
│  README.md
│
└─lua
    ├─config
    │      keymap.lua <- Setting the keymap
    │      lazy.lua <- Load plugins
    │      telescope.lua
    │
    └─plugins
            autolist.lua
            autopairs.lua
            bufferline.lua
            comment.lua
            committia.lua
            conform.lua
            diffview.lua
            gitsigns.lua
            img-clip.lua
            lazygit.lua
            lspconfig.lua
            lualine.lua
            markdown-preview.lua
            mason-tool-installer.lua
            nvim-cmp.lua
            nvim-colorizer.lua
            nvim-tree.lua
            nvim-treesitter.lua
            telescope.lua
            toggleterm.lua
            tokyonight.lua
```

## plugins

### Setting

- lazy.nvim

### Markdown preview

Neovim の中で見る（docs/adr/0003, 0004）。

- render-markdown.nvim — 表（罫線・列揃え）・見出し・コードブロックをバッファ内で描画する
  - `<leader>mp` : 描画の ON / OFF
  - `<leader>mw` : 折り返し（wrap）の ON / OFF。表が折り返されて崩れるときに OFF にする
- snacks.nvim（image モジュールのみ） — 画像リンク（`![](assets/xxx.png)`）にカーソルを置くと浮動ウィンドウで画像を表示する
  - WezTerm では文章中への埋め込み表示はできない（浮動ウィンドウのみ）
  - PNG 以外（jpg など）を表示するには ImageMagick が必要
    ```shell
    brew install imagemagick
    ```
  - 状態の確認は `:checkhealth snacks`
- markdown-preview.nvim — ブラウザでのプレビュー（予備）。`:MarkdownPreview` で開く（`<leader>ms` 停止 / `<leader>mt` 切り替え）

### Git

- git-blame.nvim
- gitsigns.nvim — 差分サインと、変更箇所（hunk）への移動（ADR-0007）
  | キー | 動作 |
  | --- | --- |
  | `]c` / `[c` | 今のファイルの次 / 前の変更箇所へ（ステージ済みも含む）。diff 画面の中では Vim 標準の `]c` / `[c` |
  | `<Space>gl` | リポジトリ全体の変更箇所を quickfix に一覧（`:cnext` / `:cprev` で順に移動） |
  | `<Space>gm` | 比較対象を「既定（未コミットの変更）」↔「main（なければ master）」でトグル。PR 前にブランチで変えた所を見る用 |
- diffview.nvim

### Completion

- cmp-buffer
- cmp-cmdline
- cmp-nvim-lsp
- cmp-path
- cmp_luasnip
- nvim-cmp
- nvim-lspconfig
- friendly-snippets
- LuaSnip
- mason-lspconfig.nvim
- mason-tool-installer.nvim
- mason.nvim

### Formatter

- conform
  - stylua(Lua)
    ```shell
    winget install Stylua.Stylua
    ```
  - black(Python)
    ```shell
    pip install balck
    ```
  - ruff_format(Python)
    ```shell
    pip install ruff
    ```
  - gofumpt(go)
    ```shell
    go install mvdan.cc/gofumpt@latest
    ```
  - goimports
    ```shell
    go install golang.org/x/tools/cmd/goimports@latest
    ```

### Finder

- nvim-tree
  - Download font from [Nerd Fonts](https://github.com/yumitsu/font-menlo-extra/blob/master/Menlo-Regular-Normal.ttf) .
- nvim-treesitter

### UI

- nvim-web-devicons
- plenary.nvim
- telescope
  - If you use live_grep in windows, you need to install ripgrep.
  - You can install below command in PowerShell.
  ```
   winget install BurntSushi.ripgrep.MSVC
  ```
- tokyonight.nvim
- bufferline.nvim
- lualine.nvim
- ルートディレクトリ名の表示（自作 `lua/config/root_path.lua`）
  - 各ウィンドウの一番上（winbar、bufferline のすぐ下）に、開いているディレクトリ（`getcwd()`）の末尾の名前を出す（例 `nvim`、ホームは `~`）
  - `nvim <ディレクトリ>` で起動すると、そのディレクトリへ `:cd` する（表示と Telescope・grep の起点がそろう）。`nvim .` は今までどおり
  - `:cd` / `:lcd` に追従する。通常のファイルと oil（ファイル一覧）に出し、ターミナル・ヘルプ・フロートには出さない

### Other

- img-clip.nvim
- autolist.nvim
- Comment.nvim
- toggleterm
- nvim-colorizer.lua
- nvim-autopairs

### Markdown table

- vim-table-mode（`\tm` でテーブルモード ON/OFF）
  - ON の間だけ: `\tdd` 行削除 / `\tdc` 列削除 / `\tic`・`\tiC` 列挿入（右・左）/ `ci|`・`di|` セル変更・削除 / `[|` `]|` `{|` `}|` セル移動 / `\ts` 並べ替え
  - `\tr` 整形（ON でなくても使える）
- 表コメント（自作 `lua/config/table_comment.lua`、markdown のみ）
  - `\cr` 行コメント: カーソル行の「コメント」列に書く（列が無ければ右端に追加）。既存コメントを編集でき、空で確定すると削除。列が全部空になったら列ごと消す
  - `\ce` セルコメント: カーソルのあるセルの末尾に `（※コメント）` を付ける。空で確定すると削除
  - コメント中の `|` は `\|` にエスケープされる。書き込み後は `:TableModeRealign` で整形

### Keymap の確認

- `:Telescope keymaps` で一覧をあいまい検索
- `:nmap <Leader>` / `:verbose nmap \cr`（どこで定義されたかも出る）

## Test

```sh
for f in spec/*_spec.lua; do nvim --headless -u NONE -l "$f" || exit 1; done
nvim --headless +qa
```

## ToDo

- [x] Imporve the view of nvim-tree
- [x] Automatically added bullet points
- [ ] Checke the spell
- [x] Fix to retuern normalmode when through terminal mode.
- - It's solved chaneg focus command.
- [x] Add code suggest in insert mode.
- [x] Code format some files.(python, go, c++, js, java)
- [x] Set floating window transparent.
      ![transplant](assets/transplant.png)
- [x] Complete the git setting.
  - [x] Set the commit comment wirtten by vim.
  - [x] Install some plugins.
- [ ] Set the ddc.
  - [ ] get formatter of markdown
- [ ] Setting lazygit.

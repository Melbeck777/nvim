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

Neovim の中で見る（docs/adr/0003, 0004, 0011）。

- render-markdown.nvim — 表（罫線・列揃え）・見出し・コードブロックをバッファ内で描画する
  - ウィンドウより広い表は、長いセルをセルの中で折り返し、列の罫線を縦にそろえて描画する（`pipe_table.wrap`、docs/adr/0011）。ファイルの中身は変えない
    - カーソルがある行は元の Markdown のテキストに戻り、その下の表示がずれる（render-markdown の仕様）
    - 折り返しは空白の位置で行い、セルの幅より長い単語（URL など）は単語の途中で切る
    - 1 列あたり数文字も取れないほど列が多い表だけは、従来どおり 1 行のまま描画する
  - `<leader>mp` : 描画の ON / OFF
  - `<leader>mw` : 折り返し（wrap）の ON / OFF。表以外の文章の折り返し用（表のセル内折り返しは wrap に関係なく働く）
- snacks.nvim（image モジュールのみ） — 画像リンク（`![](assets/xxx.png)`）にカーソルを置くと浮動ウィンドウで画像を表示する
  - WezTerm では文章中への埋め込み表示はできない（浮動ウィンドウのみ）
  - PNG のみ表示する。ImageMagick は入れない方針（脆弱性の懸念、docs/adr/0004）なので、JPG など PNG 以外は表示されない
  - snacks は PNG でも表示前に ImageMagick の `identify` を呼ぶため、画像の裏に「Image Conversion Failed … identify」というエラー文が出るが、画像に隠れて見えない（実害なし）
  - 状態の確認は `:checkhealth snacks`
- markdown-preview.nvim — ブラウザでのプレビュー（予備）。`:MarkdownPreview` で開く（`<leader>ms` 停止 / `<leader>mt` 切り替え）

### draw.io

`.drawio` / `.drawio.svg` を開くと、XML ではなく図として表示する（自作 `lua/config/drawio.lua`、docs/adr/0005, 0006）。
draw.io デスクトップの CLI で PNG に書き出し（`~/.cache/nvim/drawio/`）、snacks.nvim の image で表示する。

- 必要なもの: draw.io デスクトップ（GPL v3。変更せずに使う限り商用でも無料）
  ```shell
  brew install --cask drawio
  ```
  - Windows / Linux は公式のインストーラで入れる（`C:\Program Files\draw.io\` などの既定の場所を探す）
  - 見つからないときは警告を出して XML のまま開く
- 図の表示中のキー
  - `<leader>dx` : 図 / XML の切り替え（XML を編集するとき）
  - `]p` / `[p` : 次 / 前のページ、`<leader>dp` : ページ名から選ぶ
  - `<leader>de` : draw.io アプリで開いて編集。保存して Neovim に戻ると表示が更新される（`.drawio.png` でも使える）
- ファイルが外から書き換えられたとき（Claude Code が XML を編集した等）
  - Neovim: ビューアに戻る / Neovim の pane にフォーカスが戻ると書き出し直して表示を更新する
  - draw.io アプリ: 変更を検知してステータスバーに通知が出る。クリックすると取り込む（自動では差し替わらない）
- `.drawio.png` はただの PNG として snacks.nvim が表示する
- 中身の無いページは「ページ N は空です」と文字で出す
- ImageMagick は入れない（上の Markdown preview と同じ方針）。図の裏に snacks の identify のエラー文が出るが、図に隠れて見えない。空ページは画像を貼らないのでエラーも出ない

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

詳しくは docs/testRule.md。

```sh
nvim --headless +qa
# 自作 Lua の純粋関数
nvim --headless -u NONE -l spec/table_comment_spec.lua
nvim --headless -u NONE -l spec/drawio_spec.lua
nvim --headless -u NONE -l spec/git_hunk_spec.lua
nvim --headless -u NONE -l spec/root_path_spec.lua
# 設定一式を読んで確認
nvim --headless "+luafile spec/markdown_preview_spec.lua"
nvim --headless "+luafile spec/drawio_setup_spec.lua"
nvim --headless "+luafile spec/git_hunk_setup_spec.lua"
nvim --headless "+luafile spec/root_path_winbar_spec.lua"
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

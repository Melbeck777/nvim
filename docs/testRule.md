# Test Rule

テストランナーは使わず、Neovim 自体で実行する。コードを変えたら下の 3 つを実行し、すべて通ることを確認する。

## 1. 起動確認

```sh
nvim --headless +qa     # 何も出力されず exit 0 なら OK
```

## 2. 自作 Lua の純粋関数（設定を読まずに実行）

```sh
nvim --headless -u NONE -l spec/table_comment_spec.lua
nvim --headless -u NONE -l spec/drawio_spec.lua
```

- `spec/<module>_spec.lua` に置く。`package.path` に `lua/` を足して `require("config.<module>")` を直接呼ぶ
- 小さな `it` / `eq` ヘルパで書き、最後に `N passed, M failed` を出す。失敗があれば exit 1

## 3. プラグイン設定の確認（設定一式を読んで実行）

```sh
nvim --headless "+luafile spec/markdown_preview_spec.lua"
nvim --headless "+luafile spec/drawio_setup_spec.lua"
nvim --headless "+luafile spec/table_cell_wrap_spec.lua"
```

- init.lua を読んだ状態で、ファイルを開いて遅延読み込みされるプラグイン・キーマップ・オプションを検証する
- 失敗があれば `cq!` で exit 1
- 外部コマンド（draw.io の CLI など）はモジュールの入口（`config.drawio` の `M.system` / `M.find_exe`）を差し替えてモックする

## worktree の設定で試す

`~/.config/nvim` は本体のチェックアウトを指しているので、worktree の設定を試すときは `XDG_CONFIG_HOME` で差し替える
（プラグインの置き場 `~/.local/share/nvim/lazy` は本体と共有）。

差し替え先は**タスクごと**に、そのタスクのファイル置き場（`todo/project/neovim/<タスク名>/`）の下に作る。
`/tmp/xdg` のような共有の場所にすると、並行して動いている別タスクがリンクを付け替えて、違う worktree の設定で開いてしまうため。

```sh
T=~/Documents/private/todo/project/neovim/<タスク名>   # 例: .../neovim/drawio
mkdir -p "$T/xdg" && ln -sfn "$PWD" "$T/xdg/nvim"      # worktree のルートで実行
XDG_CONFIG_HOME="$T/xdg" nvim --headless "+Lazy! install" +qa   # 新しく足したプラグインを入れる
XDG_CONFIG_HOME="$T/xdg" nvim --headless +qa
XDG_CONFIG_HOME="$T/xdg" nvim <ファイル>                         # 目視確認
```

## 目視で確認するもの

画像表示（snacks.nvim）や描画の見た目はターミナルが要るので headless では確認できない。WezTerm で実際に開いて確認する。

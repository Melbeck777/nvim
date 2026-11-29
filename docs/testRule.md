# Test Rule

テストランナーは使わず、Neovim 自体で実行する。コードを変えたら下の 3 つを実行し、すべて通ることを確認する。

## 1. 起動確認

```sh
nvim --headless +qa     # 何も出力されず exit 0 なら OK
```

## 2. 自作 Lua の純粋関数（設定を読まずに実行）

```sh
nvim --headless -u NONE -l spec/table_comment_spec.lua
```

- `spec/<module>_spec.lua` に置く。`package.path` に `lua/` を足して `require("config.<module>")` を直接呼ぶ
- 小さな `it` / `eq` ヘルパで書き、最後に `N passed, M failed` を出す。失敗があれば exit 1

## 3. プラグイン設定の確認（設定一式を読んで実行）

```sh
nvim --headless "+luafile spec/markdown_preview_spec.lua"
```

- init.lua を読んだ状態で、ファイルを開いて遅延読み込みされるプラグイン・キーマップ・オプションを検証する
- 失敗があれば `cq!` で exit 1

## worktree の設定で試す

`~/.config/nvim` は本体のチェックアウトを指しているので、worktree の設定を試すときは `XDG_CONFIG_HOME` で差し替える
（プラグインの置き場 `~/.local/share/nvim/lazy` は本体と共有）。

```sh
mkdir -p /tmp/xdg && ln -sfn "$PWD" /tmp/xdg/nvim
XDG_CONFIG_HOME=/tmp/xdg nvim --headless "+Lazy! install" +qa   # 新しく足したプラグインを入れる
XDG_CONFIG_HOME=/tmp/xdg nvim --headless +qa
```

## 目視で確認するもの

画像表示（snacks.nvim）や描画の見た目はターミナルが要るので headless では確認できない。WezTerm で実際に開いて確認する。

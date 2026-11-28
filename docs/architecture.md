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

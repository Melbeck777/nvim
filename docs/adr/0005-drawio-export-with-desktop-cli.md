# ADR-0005: .drawio の画像化は draw.io デスクトップの CLI 書き出しで行う

- ステータス: 承認
- 日付: 2026-11-29

## コンテキスト

Neovim で .drawio を図として見るには、画像表示の仕組み（snacks.nvim image、ADR-0004）に渡せる PNG へ変換する必要がある。
個人環境だけでなく会社でも使いたいので、商用利用でも無料であることが条件。検討した選択肢:

- (a) draw.io デスクトップ（jgraph/drawio-desktop）を入れて CLI で書き出す（`drawio -x -f png -p <ページ> -o out.png in.drawio`）
- (b) Docker の書き出しイメージ（中身は draw.io デスクトップ）
- (c) node + ヘッドレス Chrome で draw.io のビューア JS を動かす非公式 npm ツール
- (d) XML を自前で解釈して簡易描画

## 決定

**draw.io デスクトップをインストールし、その CLI で .drawio を PNG に書き出す。**

- 実行ファイルは PATH の `drawio`（brew cask が作る）→ 各 OS の既定のインストール先（macOS `/Applications/draw.io.app/Contents/MacOS/draw.io`、Windows `C:\Program Files\draw.io\draw.io.exe`）の順に探す
- 書き出した PNG は `stdpath("cache")/drawio/` に置き、元ファイルより新しければ再利用する
- 見つからないときは図を出さず、インストール方法を通知して XML のまま表示する

## 理由

- 公式実装なので見た目が draw.io と一致する
- ライセンスは GPL v3（コアの jgraph/drawio は Apache-2.0）。README に「コードを変更せず as-is で使うなら any purpose で無料」とあり、会社での利用も可能
- 同じアプリで図の編集もできる（キーで起動する機能を付けられる）
- (b) は Docker デーモンの起動が前提で遅い。(c) は非公式でメンテが不安、Chrome のダウンロードも要る。(d) は見た目が大きく崩れる

## 結果

- 各環境で draw.io デスクトップのインストールが必要（macOS: `brew install --cask drawio`）。数百 MB
- 初回表示・更新時に書き出しで 1〜数秒かかる
- Electron アプリを裏で起動するため、ヘッドレスなサーバ環境では動かない可能性がある

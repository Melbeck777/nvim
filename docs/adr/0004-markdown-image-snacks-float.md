# ADR-0004: Markdown の画像は snacks.nvim の image で、カーソル位置の画像を浮動ウィンドウに表示する

- ステータス: 承認
- 日付: 2026-11-28

## コンテキスト

Markdown に貼った画像（img-clip.nvim で貼り付けている）をブラウザを開かずに見たい。端末は WezTerm 20240203 安定版に固定（wezterm プロジェクトの決定）。検討した選択肢:

- (a) カーソルを画像リンクに置いたら浮動ウィンドウで表示（snacks.nvim の image）
- (b) 文章中に常時埋め込み表示（image.nvim、snacks の inline 表示など）
- (c) キーで WezTerm の別 pane / 分割に画像を出す

WezTerm は kitty graphics protocol への対応が部分的で、Unicode プレースホルダに未対応。snacks.nvim のドキュメントでも「WezTerm では inline 表示は非対応」とされている（浮動ウィンドウは可）。

## 決定

**folke/snacks.nvim を入れ、`image` モジュールだけを有効にする。Markdown ではカーソル位置の画像を浮動ウィンドウで表示する。**

- inline 表示は WezTerm では snacks 側で自動的に無効になり、浮動ウィンドウ表示になる
- 他の snacks モジュールは有効にしない
- PNG は表示できる。ただし snacks は PNG でも表示前に必ず ImageMagick の `identify` を呼ぶため、ImageMagick なしでは画像の裏（バッファ）に「Image Conversion Failed / identify / No command available」のエラー文が出る（画像に隠れて実害なし）
- **ImageMagick は入れない方針**（脆弱性の懸念。drawio タスク questions.md Q12、2026-11-29）。JPG など PNG 以外は表示しない
- 訂正（2026-11-29）: 当初は「PNG は ImageMagick 不要。JPG などは必要になったら `brew install imagemagick` する」としていたが、上記のとおり identify が常に呼ばれることが drawio タスクの調査でわかったため訂正した

## 理由

- WezTerm 安定版で動く見込みが一番高い（ドキュメント上 float は対応）
- (b) は WezTerm がプレースホルダ非対応のため崩れやすい
- (c) は別に開く手間があり、(a) で足りなければ検討する
- img-clip.nvim の貼り付けは既定で PNG なので、ImageMagick なしでも主な用途は満たせる（identify のエラー文は画像に隠れる）

## 結果

- 画像を見るにはカーソルを画像リンクの上に置く（文章中には出ない）
- snacks.nvim が依存に増える（lazy=false, priority 高め。snacks 推奨の読み込み方）
- WezTerm を kitty / ghostty 等に替えれば inline 表示に切り替えられる

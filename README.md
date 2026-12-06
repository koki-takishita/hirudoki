# ひるどき

日替わり弁当の宅配サイト。利用者は日別献立から弁当を注文し、曜日ごとの定期注文を設定できる。管理者は弁当・日別献立・配達エリアを管理し、定期注文の生成・注文の管理・請求の集計を行う。

## 稼働環境

https://hirudoki-yj6u.onrender.com

## テストアカウント

| 役割 | メールアドレス | パスワード | ログインの画面 |
|---|---|---|---|
| 管理者 | `admin@example.com` | `meV>4Eg~v490pddb=CQZ` | https://hirudoki-yj6u.onrender.com/admin/session/new |
| 利用者 | `user@example.com` | `aQkjBkjpXKn8` | https://hirudoki-yj6u.onrender.com/session/new |

## 技術スタック

- Ruby 3.3.14、Rails 8.1（ERB＋Hotwire）
- PostgreSQL 17
- テスト：RSpec（model spec と system spec）、FactoryBot、Capybara
- 本番：Render（Docker）

## セットアップ手順

### 必要なもの

- Ruby 3.3.14
- Docker（PostgreSQL を動かす。ポート 5432 を使うので、空けておく）
- libvips（弁当の画像を縮小する。macOS は `brew install vips`、Ubuntu は `sudo apt-get install libvips`）
- Google Chrome（system spec を動かす）
- Node.js 20.19 以上（CSS の Lint だけに使う。アプリを動かすだけなら要らない）

### 手順

```sh
git clone https://github.com/koki-takishita/hirudoki.git
cd hirudoki
docker compose up -d   # PostgreSQL 17 を起動する
bin/setup              # gem のインストールと DB の準備のあと、サーバーが起動する
```

http://localhost:3000 を開く。

2回目からは `docker compose up -d` と `bin/dev` で起動する。

シードデータは、`bin/setup` が DB を初めて作るときに入る。入れ直すときは `bin/rails db:seed` を実行する（何回実行しても増えない。画面でシードの弁当名・郵便番号を変えたあとは、元の名前・郵便番号のデータがもう1件できる）。

| データ | 中身 |
|---|---|
| テストアカウント | 上の「テストアカウント」のとおり |
| 弁当 | 5件（和食・洋食・中華・ヘルシーの販売中が1件ずつと、非販売が1件）。画像つき（`db/seeds/images`。画像の無い弁当にだけ付けるので、画面で差し替えた画像は上書きしない） |
| 配達エリア | 3件（有効が2件、無効が1件） |
| 日別献立 | 実行した日から翌月の末日まで、毎日4タイプ分（提供数上限は 20）。月が変わったら `bin/rails db:seed` を実行し直すと、翌月分が足される（画面で非販売に切り替えた弁当の分は足されない） |
| 定期注文設定 | 利用者のテストアカウントに3件（月曜：和食 1個・利用中、水曜：ヘルシー 2個・利用中、金曜：中華 1個・停止中）。配達エリアは「渋谷区神南一丁目」。その曜日の設定がもうあれば足されない。画面でこの配達エリアを無効に切り替えたあとは、1件も足されない |

### テストと Lint

| 何を | コマンド |
|---|---|
| テスト | `bundle exec rspec` |
| Lint（Ruby） | `bin/rubocop` |
| Lint（CSS） | `npm ci`、`npm run lint:css` |
| 全チェック（Lint・テスト・セキュリティの検査） | `bin/ci` |

## 本番の構成

`render.yaml`（Render の Blueprint）に書いている。

- Web サービス（Docker）。ディスクを `/rails/storage` に付け、弁当の画像を置く
- PostgreSQL 17。Render の中からの接続だけを受け付ける

`main` ブランチに入ると、自動でデプロイされる（Render の既定の動き）。

## 追加したテーブル

課題の「4. データベース設計」に無いテーブルは、次の3つだけ。

| テーブル | 理由 |
|---|---|
| `active_storage_blobs`、`active_storage_attachments`、`active_storage_variant_records` | 弁当の画像（課題の4章で、型が「—」の項目）を Rails 標準の Active Storage で持つため。アップロード・縮小・削除を自分で書かずに済む |

この3つは `bin/rails active_storage:install` が作るマイグレーションのままにしていて、更新日時（`updated_at`）が無い（`active_storage_variant_records` は作成日時も無い）。課題の表にあるテーブルは、どれも作成日時と更新日時を持つ。

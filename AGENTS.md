# ひるどき

日替わり弁当の宅配サイト。利用者は日別献立から弁当を注文し、曜日ごとの定期注文を設定できる。管理者は弁当・日別献立・配達エリアを管理し、定期注文の生成・注文の管理・請求の集計を行う。
Rails 8.1（ERB＋Hotwire）、PostgreSQL。本番は Render。弁当の画像は Active Storage で Render のディスクに保存する。

既存の動きは **コードとテストが正**。ドキュメントと食い違ったらコードとテストを信じ、ドキュメントの直しを提案する。

## 開発コマンド

| 何を | コマンド |
|---|---|
| DB を起動 | `docker compose up -d` |
| 初回セットアップ | `bin/setup`、`npm ci`（stylelint だけに使う） |
| 起動 | `bin/dev` |
| テスト | `bundle exec rspec`（関係するファイルだけ → 最後に全体） |
| Lint | `bin/rubocop -a`、`npm run lint:css` |
| 全チェック（PR 前に必ず） | `bin/ci`（中身は `config/ci.rb`） |

## 設計思想

詳しい理由・良い例と悪い例は `docs/style.md`。実装の前に、触る層の節を読むこと。

### 処理は app/models に置く（Rails が用意したものだけを使う）
- その処理が「どのモデルの振る舞いか」を先に決め、そのモデルのメソッドにする
- モデル共通の振る舞いは Concern。テーブルにない概念は `app/models` の下の普通のクラス（1モデル専用なら `app/models/<モデル>/`）。フォームの項目がテーブルとずれるときも `app/models` に ActiveModel で作る（例：`Signup`）
- `app/` の直下は Rails が用意したフォルダ（assets・channels・controllers・helpers・javascript・jobs・mailers・models・views）だけ
- Controller・Job は Model のメソッドを呼ぶだけで、処理を書かない
- 理由：探す場所と命名のぶれをなくすため。Rails の外のパターンは、1つ認めると置き場所の選択肢が増え続ける
- 代わりにどうするか：Service・Form・Presenter・Decorator・Interactor・UseCase・Repository・Policy・Command は持ち込まない（フォルダもクラス名の末尾も）。外部 API の呼び方やプロンプトがモデルに溜まり始めたら、普通のクラスに切り出す

### Controller は7アクションだけ
- index / show / new / create / edit / update / destroy 以外は作らない
- 収まらない操作は「何を作る・消すのか」と言い換え、そのリソースの Controller を作る（例：いいね → `Posts::LikesController#create / #destroy`、公開・非公開 → `Admin::Posts::PublicationsController#create / #destroy`）
- 理由：URL と Controller を予測できるようにするため
- 代わりにどうするか：`member do post :publish end` は書かない

### 画面は ERB ＋ Turbo、動きは Stimulus
- まず Turbo（Drive / Frame / Stream）で作り、足りないところだけ Stimulus。JSON を返す API は作らない
- JS は `app/javascript/controllers/` の Stimulus Controller だけに書く。`<script>` 直書き・`onclick`・`document.querySelector` は使わない（target・value を使う）
- CSS は素の CSS（Propshaft）。色・余白・角丸・影はトークン（CSS 変数）だけ。`style="…"` を書かない。クラス名は意味で付け（例：`menu-card`）、組み立てない（`"badge-#{status}"` は不可）
- 理由：どの画面も ERB を読めば分かるようにするため
- 代わりにどうするか：Tailwind・React・npm のビルドは使わない。JS は importmap

### テストは RSpec ＋ FactoryBot、先に書く
- model spec と system spec の2種類で書く（課題の指定）。業務ルールは model spec、画面は system spec で主な操作だけ（操作後の結果まで確かめる）
- 新しい機能・バグ修正は、テストを先に書いて失敗を確かめてから実装する
- 入力値・期待値はベタ書き。`let` に頼らない。`sleep` を使わない
- 理由：1つの example を読むだけで「何を入れると何が起きるか」が分かるようにするため。先に書いて失敗を確かめるのは、そのテストがルールを本当に確かめていることを確認するため

### 権限は Controller の構造で守る
- 全画面ログイン必須にし、見るだけの画面を `allow_unauthenticated_access only: %i[index show]` で開ける。ログインはメールアドレスとパスワード。仕組みは自分で書く（`has_secure_password` でパスワードをハッシュ化し、Cookie のセッションに ID だけを入れる。`sessions` テーブルは作らない）
- 運営の画面は `Admin::` の下に置く。Controller の中で `if admin?` と分岐しない
- 本人のものは `current_user.posts.find(params[:id])` のように取る。他人のものは 404
- 理由：役割が少なく、テーブルと名前空間で分かれているため
- 代わりにどうするか：Pundit・CanCanCan は使わない

### 外部 API は使わない
- 決済・通知は課題の対象外。足すときは、呼び方を人間に確認してから決める

### 名前は人間に確認して決める
- 新しい概念に名前を付けるときは、実装前に人間に確認する
- クラス名は業務の名詞（例：`Signup`、`Verdict`）か役割を表す名詞（例：`Post::PhotoInspector`）。`Manager`・`Util` のような何でも入る名前や、Rails の外のパターンの名前は使わない。`default_scope` は使わない

## 境界線

**常にやる**
- テストを先に書く。終える前に `bin/ci` を通す
- コミットは1つの目的ごとに、キリのいい所でこまめにする（層・振る舞いごと。spec が通ってから。1行目は具体的に）。詳しくは `docs/style.md` の 9
- PR は「リリースできる最小の縦の単位」にする（マージすると、ユーザーか運営が1つ新しいことをできる）。目安は10〜15ファイル・テスト込みで400行前後。テスト・マイグレーションは同じ PR に入れる
- PR を出したら GitHub Actions の CI を確かめ、緑になるまで直す。マージは人間が CI の緑を見てから行う
- マイグレーションは戻せるように書き、外部キーにインデックスと DB 制約を付ける

**確認してからやる**（候補を2〜3個、理由とおすすめを添えて出し、人間が決めるまで進まない）
- 新しいモデル・テーブル・リソースの追加と、その命名
- gem の追加（判断の順番：Rails 標準 → 20〜30行で自分で書く → gem）
- データ削除を伴うマイグレーション
- 権限のルールの変更
- 外部 API・費用に関わる処理
- この設計思想から外れる実装が必要なとき

**絶対にやらない**
- `app/services`・`app/forms` など Rails が用意していないフォルダを `app/` に作る、7アクション以外のルートを足す、`default_scope` を使う
- `config/credentials*`・`config/master.key`・`.envrc`・`.env*` を編集する、API キーをコードに書く
- `db:drop`・`db:reset`・`git push --force`、main への直接 push

## アーキテクチャ概要

作りながら足す。

## 詳しいドキュメント

| 何を | どこに |
|---|---|
| 何を作るか（要件の正本） | 課題 PDF「技術試験 課題とレギュレーション」（リポジトリの外にある） |
| 設計思想の詳細 | `docs/style.md` |
| 画面デザイン | 無し（モックは提供されないので、自分で考えて実装する） |

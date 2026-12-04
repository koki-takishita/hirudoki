# 設計思想の詳細（style.md）

AGENTS.md の「設計思想」の詳しい版。各ルールは **原則・判断基準・理由・代わりにどうするか** で書く。実装の前に、触る層の節を読むこと。
括弧の番号（1.15 など）は『コードレビューで学ぶ Ruby on Rails 第三版』の項目。
例に出てくる名前（`Post`・`Comment`・`Like` など）は書き方の例で、このプロジェクトの名前は人間に確認して決める。プロジェクトに合わないルールは、理由を添えて人間と相談して直す。

- [1. Model](#1-model)
- [2. Controller・ルーティング](#2-controllerルーティング)
- [3. View・JS・CSS](#3-viewjscss)
- [4. テスト](#4-テスト)
- [5. 権限・ログイン](#5-権限ログイン)
- [6. 外部とのやりとり・Job](#6-外部とのやりとりjob)
- [7. 命名](#7-命名)
- [8. gem・その他](#8-gemその他)

---

## 1. Model

### 1-1. 処理は app/models に置く（1.15、1.17）
- 前提：Rails が用意したもの（Model・Concern・Controller・View・Helper・Job・Mailer・ActiveModel）だけを使う。37signals の Fizzy・Campfire と同じ形（`app/` の直下は assets・channels・controllers・helpers・javascript・jobs・mailers・models・views だけ）
- 原則：処理は「どのモデルの振る舞いか」を先に決め、そのモデルのメソッドにする
- 判断基準
  - モデル共通の振る舞い（メソッドとして生えるもの）→ Concern（例：投稿とコメントの「判定されて非公開になる」→ `Moderatable`）
  - モデルとは別の知識・データを持つ概念 → `app/models` の下の普通のクラス。1つのモデル専用なら `app/models/<モデル>/`、複数で使うなら直下
  - フォームの項目がテーブルとずれる（複数のモデルをまとめて作る、テーブルにない項目がある）→ まずモデルのバリデーションや `accepts_nested_attributes_for` で足りないかを考え、足りなければ `app/models/<業務の名詞>.rb` に `ActiveModel::Model`・`ActiveModel::Attributes` で作る。名前に `Form` は付けない
  - 見つけ方：モデルが本来の責務と関係ない知識（外部 API の呼び方、プロンプトの組み立て、レスポンスの解析）を持ち始めたら、隠れた概念を探す
- 理由：探す場所を1か所にし、命名のぶれをなくす。概念をクラスにすると変更が1か所で済み、モデルから独立してテストできる
- 代わりにどうするか：Service・Form・Presenter・Decorator・Interactor・UseCase・Repository・Policy・Command のパターンと、それを入れる gem は使わない。`app/` にフォルダを足さない。手元の検査（Claude Code の Hook と、設計のルールを確かめるテスト。このリポジトリには入れていない）で止める

| 置くもの | ファイル → クラス |
|---|---|
| 共通の振る舞い | `app/models/concerns/moderatable.rb` → `Moderatable` |
| 1モデル専用の役割 | `app/models/post/photo_inspector.rb` → `Post::PhotoInspector` |
| テーブルにない概念 | 例：`app/models/verdict.rb` → `Verdict`、`app/models/text_inspector.rb` → `TextInspector`（判定をするアプリの場合。自分のアプリの名前に読み替える） |
| フォーム（ActiveModel） | `app/models/signup.rb` → `Signup`（Fizzy の例。`SignupForm` にしない） |

```ruby
# 良い：モデルはクラスを呼んで結果を保存するだけ
class Post < ApplicationRecord
  include Moderatable

  def moderate
    verdict = TextInspector.new(self).verdict # メソッド名は実装時に決める（inspect は Object#inspect とぶつかるので使わない）
    hide(reason: verdict.reason) if verdict.flagged?
  end
end

# 悪い：Rails の外のパターンに処理を逃がす
PostModerationService.call(post)
PostPresenter.new(post).display_caption
```

### 1-2. 状態は文字列の enum
- 原則：`status` のような状態は、Rails の enum を文字列で持つ
- 例：`enum :status, { published: "published", hidden: "hidden" }`
- 理由：DB に読める値で残り、`post.published?`・`Post.published` が使える
- 代わりにどうするか：整数の enum や、状態を表すための真偽値を複数持つことはしない

### 1-3. スコープは名前を付けて明示的に呼ぶ（1.3）
- 原則：`Post.published` のように名前を付けて呼ぶ。`default_scope` は使わない
- 理由：`default_scope` は書いていない条件が勝手に付き、管理画面や集計で事故になる
- 代わりにどうするか：一覧のたびに `Post.published.order(created_at: :desc)` のように書く

### 1-4. 保存と Job の投入は Model のメソッドでまとめる
- 原則：「保存したら判定の Job を投げる」のような手順は、名前の付いた Model のメソッドにまとめる。Controller はそれを呼ぶだけ
- 判断基準：保存のたびに必ず要るか？ → 要らないならコールバックにしない
- 理由：コールバックにすると、テストやデータ投入のたびに Job が動き、どこで何が起きるか追いにくい
- 代わりにどうするか：`after_create_commit` で Job を投げない。メソッド名はその機能を作るときに決める
- 普通の `save` は Job を投げない。seed・管理画面・メンテナンスのスクリプトは `save` を使い、判定を動かしたい画面だけが名前の付いたメソッドを呼ぶ（3.10「保存と通知を分ける」と同じ考え方。呼べば必ず副作用が起きるメソッドを作らない）
- コールバックを使ってよいのは、そのモデルだけで完結する値の整形（`normalizes` など）だけ（1.9）

### 1-5. DB 制約を付ける（1.8）
- 原則：バリデーションだけでなく、DB にも制約を付ける
- 判断基準
  - 必須の項目 → `null: false`
  - 関連 → 外部キー制約とインデックス
  - 一意 → ユニークインデックス（例：`likes` の user×post）
  - 「どちらか一方だけ」 → check 制約（例：通報の `post_id`・`comment_id`）
  - 決まった値だけ（enum） → check 制約。文字列のカラムは、比べる前に型をそろえて `status::text IN ('published', 'hidden')` と書く。`status IN (...)` のままだと、マイグレーションで作った DB と schema.rb から作った DB で、PostgreSQL が違う文字に書き出し、`db/schema.rb` が揺れる（手元の検査で止める）
- 理由：AI の書いたコードや手作業のデータ投入でも、壊れたデータが入らない
- 代わりにどうするか：Model のバリデーションだけで済ませない

### 1-6. その他の Model のルール
| ルール | 代わりにどうするか | 番号 |
|---|---|---|
| 運営と一般ユーザーはモデルを分ける | `Admin` と `User`。フラグで見分けない | 1.2 |
| デフォルト値は DB のカラムか `attribute :x, default:` で決める | 方式を変えるときは既存データも移す | 1.4 |
| マイグレーションの中でモデルを使わない | 単純な更新は `execute` で SQL。複雑な修正は別のスクリプトにする（置き場所は要るときに決める） | 1.5 |
| 集計や値の抜き出しは DB でやる | `pluck`、`group(...).count`。preload 済みなら `map` でよい | 1.6 |
| has_many の先読みは `preload` | `eager_load` は行が膨らむので使わない | 1.7 |
| scope は必ず Relation を返す | 1件を返したいならメソッドにする | 1.10 |
| バリデーションや scope の中に `Time.current` を書かない | 日時を引数で渡す（`scope :x, ->(at = Time.current) { … }`）。テストの日時は固定値 | 1.11 |
| `dependent: :destroy` を考えなしに付けない | 大事な記録は `:restrict_with_error`・`:nullify`、または消さずに状態を持つ | 1.12 |
| 発行される SQL を確かめる | 「〜を持つ親」は `distinct` より `where(id: 子.select(:親_id))` | 1.13 |
| 条件は軽い判定を先に書く | DB・外部 API を含む判定は `&&` の右 | 1.14 |
| preload した関連に scope・`exists?`・`count` を重ねない | scope 付きの関連を定義して preload する。`present?`・`size` を使う | 1.16 |
| 複数のレコードの更新はトランザクションで囲み、中では `create!`・`update!` | 親子を `build` して一緒に `save` するなら不要 | 1.18 |
| 件数が増えうるループは `find_each` | id 順になるので、順番に依存しない処理だけ | 1.19 |
| バリデーションは最初から厳しく | 範囲・型まで検証し、DB の型・NOT NULL と揃える | 1.21 |

---

## 2. Controller・ルーティング

### 2-1. Controller は7アクションだけ
- 原則：index / show / new / create / edit / update / destroy 以外のアクションは作らない
- 判断基準：7つに収まらない操作は「何を作る・消すのか」と言い換え、そのリソースの Controller を作る

| 操作 | Controller |
|---|---|
| いいね・取り消し | `Posts::LikesController#create / #destroy` |
| 通報 | `Posts::ReportsController#create` |
| 運営の公開・非公開 | `Admin::Posts::PublicationsController#create / #destroy` |

- 対象外：Rails・gem が作るルート（`rails/`・`active_storage/`・`turbo/` で始まるもの、`/up`）
- 理由：URL と Controller を予測できるようにし、AI が例外に流れないようにする。手元の検査で止める
- 代わりにどうするか：`member do post :publish end` のような独自アクションは書かない

### 2-2. Controller は Model を呼ぶだけ
- 原則：Controller に処理の手順を書かない。取得・Model のメソッドの呼び出し・画面の切り替えだけにする
- 理由：処理の置き場所を app/models に揃えるため（1-1）

### 2-3. パラメータは `params.expect` で受け取る
- 原則：`params.expect(post: [:caption, :photo])` と書く
- 理由：形の違うパラメータが来たら 400 になり、想定外の値で例外にならない
- 代わりにどうするか：`params.require(:post).permit(...)` は新しく書かない
- 許可していない値が来たら：開発・テストでは例外にする（`action_on_unpermitted_parameters`。4.14）。本番は Rails の既定のままで、許可していない値は使われずに捨てられる

### 2-4. その他の Controller のルール
| ルール | 代わりにどうするか | 番号 |
|---|---|---|
| ルーティングは `resources` / `resource` で書き、第一引数は名詞 | 操作はネストしたサブリソースにする | 3.1 |
| Controller にモデルの知識を持たせない | 関連の組み立て・保存の手順はモデルのメソッドに | 3.2 |
| 一覧には必ず order を付け、最後に `id` を足す | `order(created_at: :desc, id: :desc)`。default_scope では付けない | 3.6 |
| ネストしたら `module:` を付け、名前空間とファイルの置き場所を揃える | `resources :likes, module: :posts` → `app/controllers/posts/likes_controller.rb` | 3.7 |
| 目的の違う更新を1つの `update` に詰め込まない | 「属性の編集」か「イベント」かで分け、イベントはサブリソースの `create` | 3.8 |
| index に作成フォームを同居させない | 一覧に出したいときは Turbo Frame で new のフォームを埋め込む。失敗したら `render :new, status: :unprocessable_content` | 3.12 |
| 戻り値を見ない `destroy` は書かない | `destroy!`。`restrict_with_error` のモデルだけ `destroy` の戻り値で分岐する | 3.13、1.12 |
| ログイン中の人にとって1つしかないものは単数形の `resource` | `resource :profile`（URL に id を入れない） | 3.14 |

---

## 3. View・JS・CSS

ERB ＋ Hotwire。

### 3-1. JS は Stimulus の Controller に書く（2.10、2.11）
- 原則：動きはすべて `app/javascript/controllers/` の Stimulus Controller に書く
- 判断基準
  - Stimulus Controller は自分の配下の DOM だけを触る。外の要素が要るなら value で HTML から渡す
  - ページ遷移は `link_to`、データの変更（POST / PATCH / DELETE）は `button_to`、JS だけ動かすものは `button_tag`
- 理由：JS の置き場所を1か所にし、HTML と JS の関係を明示的に保つ
- 代わりにどうするか：`<script>` の直書き、`onclick` などの属性、`document.querySelector` は使わない。target と `this.element` を使う

### 3-2. 画面の更新は Turbo で行う（2.13）
- 原則：まず Turbo（Drive / Frame / Stream）で作り、足りないところだけ Stimulus で補う
- 判断基準：サーバーは HTML を返す。JS に渡す値も JSON ではなく HTML の data 属性で渡す
- Turbo で使う ID は `turbo_` で始め、具体的な名前にする（例：`turbo_post_123_comments`）
- 理由：どの画面も ERB を読めば分かるようにする
- 代わりにどうするか：JSON を返す API、React・Vue・jQuery は使わない。JS は importmap で読み込み、npm でビルドしない

### 3-3. CSS は素の CSS とトークン（2.6）
- 原則：デザインのトークンと部品を CSS に移す
  - トークン → `app/assets/stylesheets/tokens.css` の `:root`
  - 部品 → 部品ごとに1ファイル（例：`components/menu_card.css`）。クラス名は意味で付け、接頭辞は付けない（例：`.menu-card`）
- 判断基準：色・余白・角丸・影はトークン（CSS 変数）だけを使い、数値を直接書かない
- 機械での確認：stylelint を CI と手元の確認でだけ `npx` で動かす。アプリと Docker イメージには Node を入れない
- 理由：色・余白の値を1か所で管理し、画面ごとのぶれをなくす
- 代わりにどうするか：Tailwind・Bootstrap は使わない。`style="…"` を書かない。クラス名を組み立てない（`"badge-#{status}"` は不可。フルで書いて検索できるようにする。手元の検査で止める）

### 3-4. ビュー全般
| ルール | 番号 |
|---|---|
| ビューに複雑な処理を書かない。ヘルパーか Model に移し、ビューは結果を表示するだけ | 2.1 |
| I18n のキーは絶対キーで書く。日付・時刻は `I18n.l` で表示し、`strftime` を直接使わない | 2.5、2.12 |
| 一時的に使えない機能は隠さず非活性にして理由を出す。権限で見せたくないものは隠す | 2.4 |
| パーシャルのルート要素にマージンを付けない。配置する親側で付ける | 2.8 |
| HTML タグは意味で選び、見た目の調整は CSS クラスで行う | 2.9 |
| 「詳細」リンクを作らず、タイトルや写真・カード自体をリンクにする | 2.7 |

- 代わりにどうするか：Draper・ViewComponent は使わない（表示の処理はヘルパーと Model）

---

## 4. テスト

RSpec ＋ FactoryBot。参考書 第4章。

### 4-1. テストの種類と役割（4.4、4.5、4.8、4.19）
- テストは model spec と system spec の2種類で書く（課題の指定）。業務ルールは model spec で細かく確かめる。画面は system spec で主な操作だけを確かめ、操作後の結果まで確認する
- system spec は、画面が変わる前に前の画面の似たリンクを押して、ときどき落ちる。押した（`click_on`・`click_button`・`find(...).click`）次の行で、新しい画面の見出しなどを `expect(page).to have_...` で待つ。押して終わるヘルパー（ログインなど）も、最後に待つ。リンクは `exact: true` で押す
- 押す操作を `expect { … }.to change(…)` で囲まない（リクエストが終わる前に数えてしまう）。押して、画面を待ってから、DB を確かめる
- Rails・ライブラリ自体の機能はテストしない。デザインに依存するテスト（クラス名で要素を探すなど）は書かない
- 権限は system spec で「ログインしていない場合」と「他人のものを指定した場合」を確かめる

### 4-2. 書き方
| ルール | 番号 |
|---|---|
| 準備・実行・検証の順に書く。DRY より読みやすさを優先する | 4.15 |
| 入力値・期待値はベタ書きにし、期待値の根拠をテストの中で示す | 4.3、4.7 |
| `let` に頼らず、`before` やローカル変数を使う。検証に要らない値は含めない | 4.6、4.18 |
| `it` に「〜が正しいこと」と書かず、具体的な結果を書く | 4.1、4.2、4.13 |
| 「されないこと」を確かめるときは、「されること」の条件も一緒に確かめる | 4.12 |
| `sleep` は使わず、`expect(page).to have_...` で待つ | 4.17 |

```ruby
# 良い：具体的な結果と、根拠の見える値
it "140字を超えるひとことは保存できない" do
  post = build(:post, caption: "あ" * 141)
  expect(post).not_to be_valid
end

# 悪い：何が正しいのか分からない
it "バリデーションが正しいこと" do
  expect(post).to be_valid
end
```

### 4-3. FactoryBot（4.9、4.10、4.11）
- 定義はバリデーションが通る最小限にし、モデルのデフォルト値は書かない
- 特定の状態が必要なときは trait で明示する（例：`create(:post, :hidden)`）

### 4-4. 先に書く
- 新しい機能・バグ修正はテストを先に書き、失敗を確かめてから実装する
- 代わりにどうするか：Minitest・fixtures は使わない

---

## 5. 権限・ログイン

利用者の種類は AGENTS.md に書く（例：ログインしていない人（見るだけ）、ログインした人、運営（`admins`））。

### 5-1. 最初からログイン必須にする（5.14）
- 原則：`ApplicationController` で全画面ログイン必須にし、見るだけの画面だけ `allow_unauthenticated_access only: %i[index show]` で許可する
- 理由：許可し忘れても「見られない」側に倒れる
- 作り方：ログインはメールアドレスとパスワード（ハッシュ化して保存。課題の指定）。仕組みの作り方（Rails 8 のログイン生成コマンドを使うか、自分で書くか）は、ログインを作るときに人間と決める

### 5-2. セッションには ID だけ（3.4）
- 原則：Cookie のセッションに `user_id`（運営は `admin_id`）だけを入れる。`sessions` テーブルは作らない
- 判断基準：運営とユーザーはキーを分け、同じ人が両方に同時にログインしても互いに影響しない
- ログインのときはセッションを作り直す（`reset_session`。セッションの乗っ取りを防ぐ）。もう一方のキー（運営なら `user_id`）だけは残す
- ログアウトは自分のキーだけを消す（運営は `session.delete(:admin_id)`）。同じブラウザのもう一方のログインを外さないため

### 5-3. 運営は名前空間で分ける（3.3、3.11）
- 原則：運営の画面は `Admin::` の下に置き、`Admin::ApplicationController` で運営のログインを確かめる
- 代わりにどうするか：Controller の中で `if admin?` のように分岐しない
- 運営のモデルが `Admin` のとき、`Admin::` の名前空間はモジュールでなくそのクラスになる。`Style/ClassAndModuleChildren` に合わせ、`class Admin` の中に入れ子で Controller を書く

### 5-4. 本人のものは current_user から取る（3.9）
- 原則：`current_user.posts.find(params[:id])` のように取る。他人のものは 404 になる
- 代わりにどうするか：`Post.find` してから持ち主を確かめない

### 5-5. プロフィールの更新は取り直してから（3.5）
- 原則：`current_user` を直接更新せず、`User.find(current_user.id)` で取り直してから更新する
- 理由：バリデーションに失敗したとき、画面のヘッダーなどに失敗した値が出てしまう

- 権限のルールを変えるときは人間に確認する。Pundit・CanCanCan は使わない（Policy を作っても中身が「本人かどうか」だけになる）

---

## 6. 外部とのやりとり・Job

- このアプリでは外部 API を使わない（決済・通知は課題の対象外）。足すときは、呼び方を人間に確認してから決める

---

## 7. 命名

- 新しい概念に名前を付けるときは、実装前に人間に確認する
- 中間テーブルは構造ではなく関係の意味で名付ける（例：`post_users` ではなく `likes`）（1.1）
- メソッド名は処理が推測できる具体的な名前にする（5.10）。真偽を返すものは `?`、失敗で例外を出すものは `!`
- 普通のクラスは業務の名詞か、役割を表す名詞（〜er／〜or）にする。`〜Inspector`・`〜Generator`・`〜Notifier` のような形もよい。ファイルの場所は名前空間にそろえる（`Post::PhotoInspector` → `app/models/post/photo_inspector.rb`）
- `Manager`・`Util` のような何でも入る名前と、`Service`・`Form`・`Presenter`・`Decorator`・`Interactor`・`UseCase`・`Repository`・`Policy`・`Command` で終わる名前は使わない（`Query` は業務の名詞として使うことがあるので止めない）
- 英語にしにくい言葉はローマ字でよい
- 同じ概念は1つの英語にそろえる（例：「非公開」は必ず `hidden`。`unpublish` と混ぜない）
- CSS のクラス名は、何の部品かが分かる名前をハイフンでつなぐ（例：`menu-card`。`card` だけにしない）。接頭辞は付けない

---

## 8. gem・その他

### 8-1. gem を足すとき（5.7、5.9、5.13）
- 人間に確認してから入れる。候補を2〜3個、理由とおすすめを添えて出す
- 判断の順番：Rails 標準で足りないか → 20〜30行で自分で書けないか → gem
- 将来要りそう、では入れない（YAGNI）
- 使う前に gem のメソッドとドキュメントを調べる
- Gemfile でバージョンを固定しない。固定するなら理由をコメントに書く

### 8-2. 環境の違い（5.2）
- コードの中で `Rails.env` を見て分岐しない
- 環境ごとの値（API キーなど）は、設定（`config/` の設定ファイルや initializer）で `ENV.fetch` して読み、足りなければ起動時に気づけるようにする。アプリのコードの中で `ENV` を直接読まない
- 開発環境の DB は本番と同じ PostgreSQL（手元は 17）。Job も本番と同じく、Rails の既定（`:async`。アプリと同じプロセスの中で動かす）で動かす。動く Job は Active Storage のものだけで、自分で書く Job は無い（Solid Queue は入れていない）。テストだけは Rails のテスト用の仕組み

### 8-3. その他の書き方
| ルール | 代わりにどうするか | 番号 |
|---|---|---|
| seed・スクリプトでは `create!` | 失敗に気づけるようにする | 5.1 |
| 「なんとなく」の nil 対策（`&.`・`return if x.nil?`）を書かない | 必須の値は NOT NULL で保証する。AI が書きがちなのでレビューで見る | 5.3 |
| 空のファイル（ヘルパー・spec）を残さない | `config.generators` で作らないように設定する | 5.4 |
| 予想できる失敗を例外と `rescue` で処理しない | 事前に確かめて `save` の真偽で分岐する。例外はネットワーク障害など防げないものだけ（外部 API の失敗はこちら） | 5.5 |
| `send`・`public_send` でメソッド名を組み立てて呼ばない | `case` で明示的に分岐し、想定外は `ArgumentError` | 5.6 |
| `each` と結果を貯める変数を組み合わせない | `map`・`filter_map`・`sum` などの Enumerable | 5.8 |
| 1つのメソッド・クラスには1つの役割 | 名前と中身を一致させる。複雑なら小さなクラスに分ける（`app/models` の下） | 5.11 |
| if / else は肯定形で書く | `unless` と `\|\|` を組み合わせない | 5.12 |
| 外から呼ばないメソッドは `private` | — | 5.15 |
| コメントには「なぜそうしたか」だけを書く | コードを読めば分かる説明は書かない。`TODO`・`FIXME`・`NOTE` を使う。見分け方は 8-4 | 5.16 |
| レビューの指摘は「好み」か「良し悪し」かを分ける | AI レビューの指摘を受けるかの判断にも使う。好みの指摘は既存の書き方に合わせるかで決める | 5.17 |

### 8-4. コメント（5.16）

参考：伊藤淳一氏（ソニックガーデン）の記事「AIにありがちな『イマイチなコードコメント』9パターン」（https://qiita.com/jnchito/items/636c519c0b1d347c79b7）。

- 原則：コメントは、読む人の「なぜこうするのか」に答えるものだけを書く。迷ったら書かない
- 理由：AI は「それらしいコメント」をたくさん書く。イマイチなコメントは、邪魔になるだけでなく、コードを分かりにくくする
- 書いたコメントは、コミットの前に1つずつ下の表と突き合わせる。当てはまったら、消すか書き直す

| # | イマイチなコメント | 代わりにどうするか |
|---|---|---|
| 1 | コードを読めば分かることを書いている（「単価×数量の合計を返す」） | 消す。残すのは理由だけ（「小数が入るので、丸め誤差を避けるために `to_d` で変換する」） |
| 2 | 書く場所がずれている（メソッドの中の1行の説明が、`def` の上にある） | 説明したい行のすぐ上に書く。`def` の上は、そのメソッドの概要だけ |
| 3 | 仕様が変わった時点でしか意味がない（「〇〇が必須になった」「△△から変更」） | コードには今の仕様だけを書く。変わった経緯は、コミットメッセージと PR の本文に書く（9-4） |
| 4 | 呼ばれ方・呼ばれる場所を書いている（「〇〇Controller から△△のときに呼ばれる」） | 呼ばれる側には書かない。要るなら、呼ぶ側の行の上に書く |
| 5 | コードに出てこない言葉を使っている | コードに出てくる名前と、課題の業務の言葉で書く |
| 6 | 日本語として意味が通らない・2通りに読める | 声に出して読めるか、何が何をするのかが1通りに決まるかを確かめて、書き直す |
| 7 | 読むと別の疑問がわく（「このクラスは画面から使われていない」→ では、なぜあるのか） | 読んだ人が次に持つ疑問の答えまで書く（「過去のデータを残すために、モデルとテーブルを残している」） |
| 8 | ほぼ同じ内容が2か所にある（コールバックの行と、呼ばれるメソッドの両方） | 片方だけに書く。仕様の説明なら、コメントではなくテストの説明文に書く（4-2） |
| 9 | そのクラスの役割から離れた話を書いている（モデルに、画面や Controller の都合） | モデルには画面・Controller の話を書かない。どうしても要るときだけ、理由を添える |

```ruby
# 悪い：読めば分かる（1）。経緯を書いている（3）
# 単価 x 数量の総和を合計金額として返す。税込みの表示に変更した
def total_price
  items.sum { |item| item.unit_price * item.quantity }
end

# 良い：なぜそうするのかだけ
def total_price
  # unit_price には小数が入ることがあるので、to_d で BigDecimal にして丸め誤差を避ける
  items.sum { |item| item.unit_price.to_d * item.quantity }
end
```

- ルールにしても、AI は 100% は守らない。この9つに無いイマイチなコメントもある。最後は人間が読んで確かめる

## 9. コミット

参考：伊藤淳一氏（ソニックガーデン）の記事「コミットの粒度」（https://levtech.jp/media/article/column/detail_586/）。「細かいほどよい」ではなく、**目的ごとのまとまり**と**キリのいいタイミング**が基準。

### 9-1. 1コミット＝1つの目的
- 無関係な修正（体裁の直し・ついでの修正）を混ぜない。混ぜると revert・cherry-pick で、不要な変更も一緒に動く。ついでの修正は別のコミット（大きければ別ブランチ・別 PR）
- 目的の例：テーブルと制約を足す／あるモデルの1つのルールを足す／1つの画面を作る／既存の動きを変える
- 1つの PR（リリースできる縦の単位）は、複数のコミットで作る。PR を読む人は、コミットごとに読める

### 9-2. 動く状態でコミットする
- 関係する spec が通ってからコミットする。戻した先が壊れていると、安心して戻せない
- テストを先に書く（赤）ときは、**1つの振る舞いごとに、テストと実装を一緒に**、緑になってからコミットする。テストだけの赤いコミットは作らない
- コミットの前に `git diff --cached` で、デバッグ出力・関係ない変更が無いかを見る。ファイルを指定して add する（`git add -A`・`git add .`・`git add -u`・`git commit -a` は手元の Hook が止める。同じフォルダを使う別のセッションの変更や、関係ない変更を巻き込むため）

### 9-3. キリのいいタイミングで、こまめにコミットする
- 層（マイグレーション・モデル・Controller・画面）、または1つの振る舞いを作って spec が通ったら、すぐコミットする。全部作り終えてからまとめない
- 未コミットが 10 ファイル・300 行を超えたら黄信号（編集のあとに手元の Hook が注意を出す。ここでコミットする）
- 1コミットは 15 ファイル・500 行まで。超えると `git commit` を手元の Hook が止める。スキーマ・ロケール・ロックファイルは数えない
- どうしても分けられないとき（gem の追加で生成されたファイルなど）は、コミットメッセージの2行目以降に「分けられない理由：〜」を書く。分けるのが面倒なだけのときには使わない

### 9-4. メッセージ
- 1行目は、何をしたかを具体的に書く（「商品番号を入力必須にする」「同じ商品は一度しか買えないようにする」）。「修正」「更新」「WIP」だけ、「〇〇.rb の修正」の連発は不可
- 背景・Issue の URL・判断の理由は、2行目以降に書く（軽微な変更には要らない）。基準は「このコミットの詳しい情報は、未来の開発者の役に立つか」
- レビュー対応も、1行目に中身を書く（「fooメソッドを private にする」）。レビュー対応であることは2行目以降に書く
- 軽微なコミット（タイポ・Lint の直し）を連続させない。まだ push していなければ `git commit --amend` で直前のコミットに入れる（push したあとは新しいコミットにする。force push はしない）

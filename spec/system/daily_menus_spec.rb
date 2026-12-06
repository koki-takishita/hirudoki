require "rails_helper"

RSpec.describe "献立一覧" do
  describe "2026/12/03（木）9:00 に、12/3 の献立が2件（鮭は残り 12 個、ハンバーグは売り切れ）あるとき" do
    before do
      travel_to Time.zone.local(2026, 12, 3, 9, 0, 0)
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese", price: 600, position: 10,
                              description: "脂ののった銀鮭を塩焼きにしました。")
      salmon.image.attach(io: file_fixture("bento.jpg").open, filename: "bento.jpg")
      hamburg = create(:bento, name: "デミグラスハンバーグ弁当", bento_type: "western", price: 680, position: 20)
      # 並び（弁当の表示順の小さい順）を確かめるので、表示順の大きいハンバーグの献立を先に登録する
      hamburg_menu = create(:daily_menu, bento: hamburg, served_on: Date.new(2026, 12, 3), capacity: 3)
      salmon_menu = create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 3), capacity: 20)
      # 鮭：上限 20 −（注文済 3 ＋ 注文済 3 ＋ 受取済 2）＝ 残り 12。キャンセル済みの 3個は数えない
      create(:order, daily_menu: salmon_menu, quantity: 3)
      create(:order, daily_menu: salmon_menu, quantity: 3)
      create(:order, daily_menu: salmon_menu, quantity: 2, status: "received")
      create(:order, daily_menu: salmon_menu, quantity: 3, status: "canceled")
      # ハンバーグ：上限 3 − 注文済 3 ＝ 残り 0
      create(:order, daily_menu: hamburg_menu, quantity: 3)
      # 鮭の評価は、前の日（12/2）の献立の注文に付いた2件（評価は弁当ごとに集める）。平均は (4 + 5) / 2 = 4.5
      past_salmon_menu = create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 2))
      create(:review, rating: 4, created_at: Time.zone.local(2026, 12, 2, 13, 0, 0),
                      order: create(:order, daily_menu: past_salmon_menu, status: "received"))
      create(:review, rating: 5, comment: "鮭が大きくて満足でした。", created_at: Time.zone.local(2026, 12, 2, 18, 0, 0),
                      order: create(:order, daily_menu: past_salmon_menu, status: "received"))
    end

    it "ログインせずに開くと、先頭の日（当日）の献立が、弁当の表示順に出る" do
      visit root_path

      expect(page).to have_css "h1", text: "2026年12月3日（木）の献立"
      expect(page).to have_select "提供日", selected: "2026年12月3日（木）"
      expect(page).to have_select "弁当タイプ", selected: "すべて", options: %w[すべて 和食 洋食 中華 ヘルシー]
      expect(page).to have_text "注文・変更は当日 10:00 まで"
      expect(all("li h2").map(&:text)).to eq %w[鮭の塩焼き弁当 デミグラスハンバーグ弁当]
    end

    it "献立には、弁当タイプ・価格・画像・残数が出る。残数が 0 の献立は「売り切れ」、画像の無い弁当は「画像なし」と出る" do
      visit root_path

      within "li", text: "鮭の塩焼き弁当" do
        expect(page).to have_text "和食"
        expect(page).to have_text "¥600 税抜"
        expect(page).to have_text "残り 12 個"
        expect(page).to have_css "img[alt='鮭の塩焼き弁当の画像']"
      end
      within "li", text: "デミグラスハンバーグ弁当" do
        expect(page).to have_text "洋食"
        expect(page).to have_text "¥680 税抜"
        expect(page).to have_text "売り切れ（残り 0 個）"
        expect(page).to have_text "画像なし"
      end
    end

    it "弁当タイプ「洋食」で絞り込むと、洋食の献立だけが出て、選んだ値がセレクトに残る" do
      visit root_path
      select "洋食", from: "弁当タイプ"
      click_button "絞り込む"

      expect(page).to have_select "弁当タイプ", selected: "洋食"
      expect(page).to have_select "提供日", selected: "2026年12月3日（木）"
      expect(page).to have_text "デミグラスハンバーグ弁当"
      expect(page).to have_no_text "鮭の塩焼き弁当"
    end

    it "献立の無い提供日（12/5）で絞り込むと、「条件に合う献立はありません」と出る" do
      visit root_path
      select "2026年12月5日（土）", from: "提供日"
      click_button "絞り込む"

      expect(page).to have_css "h1", text: "2026年12月5日（土）の献立"
      expect(page).to have_select "提供日", selected: "2026年12月5日（土）"
      expect(page).to have_text "条件に合う献立はありません"
      expect(page).to have_no_text "鮭の塩焼き弁当"
    end

    it "選択肢に無い提供日（15日先）と弁当タイプを URL で送ると、先頭の日の「すべて」の献立が出る" do
      visit root_path(served_on: "2026-12-18", bento_type: "italian")

      expect(page).to have_css "h1", text: "2026年12月3日（木）の献立"
      expect(page).to have_select "提供日", selected: "2026年12月3日（木）"
      expect(page).to have_select "弁当タイプ", selected: "すべて"
      expect(page).to have_text "鮭の塩焼き弁当"
      expect(page).to have_text "デミグラスハンバーグ弁当"
    end

    it "日付として読めない提供日を URL で送っても、エラーの画面にせず、先頭の日の献立が出る" do
      visit root_path(served_on: "きのう")

      expect(page).to have_css "h1", text: "2026年12月3日（木）の献立"
      expect(page).to have_text "鮭の塩焼き弁当"
    end

    it "献立の行を押すと、ログインしていなくても献立の詳細に移り、弁当の内容・平均評価・提供日・注文受付・受付期限が出る" do
      visit root_path
      click_on "鮭の塩焼き弁当"

      expect(page).to have_css "h1", text: "鮭の塩焼き弁当"
      expect(page).to have_title "鮭の塩焼き弁当 | ひるどき"
      expect(page).to have_text "脂ののった銀鮭を塩焼きにしました。"
      expect(page).to have_text "和食"
      expect(page).to have_text "¥600 税抜"
      expect(page).to have_css "img[alt='鮭の塩焼き弁当の画像']"
      # 平均 4.5 の星は、四捨五入して5つ
      expect(page).to have_text "★★★★★ 4.5（2件）"
      expect(find("dt", text: "提供日").sibling("dd")).to have_text "2026年12月3日（木）", exact: true
      expect(find("dt", text: "注文受付").sibling("dd")).to have_text "受付中（残り 12 個）", exact: true
      expect(find("dt", text: "受付期限").sibling("dd")).to have_text "2026年12月3日（木）10:00 まで", exact: true
    end

    it "献立の詳細に、税込の価格と「この弁当を注文する」が出る。ログインしていない人には、ログインの画面に移ることも出る" do
      visit root_path
      click_on "鮭の塩焼き弁当"

      expect(page).to have_css "h1", text: "鮭の塩焼き弁当"
      # 600円 ＋ 消費税 48円
      expect(page).to have_text "¥600 税抜（税込 ¥648）"
      expect(page).to have_link "この弁当を注文する"
      expect(page).to have_text "ログインしていない場合は、ログイン画面に移ります"
    end

    it "ログインしている人の献立の詳細には、「ログイン画面に移ります」は出ない" do
      log_in_as_user
      click_on "鮭の塩焼き弁当"

      expect(page).to have_link "この弁当を注文する"
      expect(page).to have_no_text "ログインしていない場合は、ログイン画面に移ります"
    end

    it "売り切れの献立の詳細には、「この弁当を注文する」の代わりに、押せない「売り切れのため注文できません」が出る" do
      visit root_path
      click_on "デミグラスハンバーグ弁当"

      expect(page).to have_css "h1", text: "デミグラスハンバーグ弁当"
      # 680円 ＋ 消費税 54円（54.4円を切り捨て）
      expect(page).to have_text "¥680 税抜（税込 ¥734）"
      expect(page).to have_button "売り切れのため注文できません", disabled: true
      expect(page).to have_no_link "この弁当を注文する"
      expect(page).to have_no_text "ログインしていない場合は、ログイン画面に移ります"
    end

    it "献立の詳細に、評価の一覧が新しい順に出る。コメントの無い評価は星だけ出る" do
      visit root_path
      click_on "鮭の塩焼き弁当"

      expect(page).to have_css "h2", text: "みんなの評価（2件）"
      within "section", text: "みんなの評価（2件）" do
        expect(all("li").map(&:text)).to eq ["★★★★★\n鮭が大きくて満足でした。", "★★★★☆"]
      end
    end

    it "献立の詳細の「‹ 2026年12月3日（木）の献立へ」を押すと、その提供日の献立一覧に戻る" do
      visit root_path
      click_on "鮭の塩焼き弁当"
      expect(page).to have_css "h1", text: "鮭の塩焼き弁当"
      click_on "‹ 2026年12月3日（木）の献立へ", exact: true

      expect(page).to have_css "h1", text: "2026年12月3日（木）の献立"
      expect(page).to have_select "提供日", selected: "2026年12月3日（木）"
      expect(page).to have_text "デミグラスハンバーグ弁当"
    end

    it "売り切れで評価の無い献立の詳細には、「受付終了（売り切れ）」「評価はまだありません」「画像なし」と出る" do
      visit root_path
      click_on "デミグラスハンバーグ弁当"

      expect(page).to have_css "h1", text: "デミグラスハンバーグ弁当"
      expect(find("dt", text: "注文受付").sibling("dd")).to have_text "受付終了（売り切れ）", exact: true
      expect(page).to have_text "画像なし"
      expect(page).to have_css "h2", text: "みんなの評価（0件）"
      expect(page).to have_text "評価はまだありません", count: 2
      expect(page).to have_no_text "★"
    end
  end

  it "平均評価の数字は小数第2位を四捨五入し、星は平均を四捨五入した数になる" do
    japanese_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), bento: create(:bento, bento_type: "japanese"))
    western_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), bento: create(:bento, bento_type: "western"))
    chinese_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), bento: create(:bento, bento_type: "chinese"))
    # 和食：(3 + 4) / 2 = 3.5 → 星4つ。洋食：(3 + 3 + 3 + 4 + 4) / 5 = 3.4 → 星3つ。中華：(4 + 4 + 4 + 5) / 4 = 4.25 → 4.3
    { japanese_menu => [3, 4], western_menu => [3, 3, 3, 4, 4], chinese_menu => [4, 4, 4, 5] }.each do |menu, ratings|
      ratings.each { |rating| create(:review, rating:, order: create(:order, daily_menu: menu, status: "received")) }
    end

    travel_to Time.zone.local(2026, 12, 3, 9, 0, 0) do
      visit daily_menu_path(japanese_menu)
      expect(page).to have_text "★★★★☆ 3.5（2件）"
      visit daily_menu_path(western_menu)
      expect(page).to have_text "★★★☆☆ 3.4（5件）"
      visit daily_menu_path(chinese_menu)
      expect(page).to have_text "★★★★☆ 4.3（4件）"
    end
  end

  it "星の数は、表示する平均（小数第1位まで）から決める（平均 4.45 は「4.5」と出て、星は5つ）" do
    menu = create(:daily_menu, served_on: Date.new(2026, 12, 3))
    # 5 が 9件、4 が 11件：(45 + 44) / 20 = 4.45
    (([5] * 9) + ([4] * 11)).each do |rating|
      create(:review, rating:, order: create(:order, daily_menu: menu, status: "received"))
    end

    travel_to Time.zone.local(2026, 12, 3, 9, 0, 0) do
      visit daily_menu_path(menu)

      expect(page).to have_text "★★★★★ 4.5（20件）"
    end
  end

  it "弁当の説明に HTML のタグが入っていても、文字のまま出す。説明が無い弁当では、説明の枠を出さない" do
    with_tag = create(:daily_menu, served_on: Date.new(2026, 12, 3),
                                   bento: create(:bento, bento_type: "japanese", description: "<b>太字</b>の説明"))
    without_description = create(:daily_menu, served_on: Date.new(2026, 12, 3),
                                              bento: create(:bento, bento_type: "western", description: ""))

    travel_to Time.zone.local(2026, 12, 3, 9, 0, 0) do
      visit daily_menu_path(with_tag)
      expect(page).to have_css ".menu-detail__description", text: "<b>太字</b>の説明"
      expect(page).to have_no_css ".menu-detail__description b"

      visit daily_menu_path(without_description)
      expect(page).to have_css "h1"
      expect(page).to have_no_css ".menu-detail__description"
    end
  end

  # テスト環境は、404 の画面の代わりに例外の詳しい画面を出す設定なので、例外の名前で確かめる
  it "非販売の弁当の献立の詳細を URL で開くと、404 になる（販売中の弁当の献立は開ける）" do
    for_sale_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3),
                                        bento: create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese"))
    not_for_sale_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3),
                                            bento: create(:bento, name: "デミグラスハンバーグ弁当", bento_type: "western",
                                                                  for_sale: false))

    travel_to Time.zone.local(2026, 12, 3, 9, 0, 0) do
      visit daily_menu_path(for_sale_menu)
      expect(page).to have_css "h1", text: "鮭の塩焼き弁当"

      visit daily_menu_path(not_for_sale_menu)
      expect(page).to have_text "ActiveRecord::RecordNotFound"
      expect(page).to have_no_text "デミグラスハンバーグ弁当"
    end
  end

  it "締切の 10:00:00 ちょうどは献立の詳細を開け、10:00:01 を過ぎると 404 になる" do
    daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), bento: create(:bento, name: "鮭の塩焼き弁当"))

    travel_to Time.zone.local(2026, 12, 3, 10, 0, 0) do
      visit daily_menu_path(daily_menu)
      expect(page).to have_css "h1", text: "鮭の塩焼き弁当"
    end

    travel_to Time.zone.local(2026, 12, 3, 10, 0, 1) do
      visit daily_menu_path(daily_menu)
      expect(page).to have_text "ActiveRecord::RecordNotFound"
      expect(page).to have_no_text "鮭の塩焼き弁当"
    end
  end

  it "提供日の選択肢は、当日〜14日先の15日（10:00:00 ちょうどは、まだ当日を選べる）" do
    travel_to Time.zone.local(2026, 12, 3, 10, 0, 0) do
      visit root_path

      expect(page).to have_css "h1", text: "2026年12月3日（木）の献立"
      options = find_field("提供日").all("option").map(&:text)
      expect(options.size).to eq 15
      expect(options.first).to eq "2026年12月3日（木）"
      expect(options.last).to eq "2026年12月17日（木）"
    end
  end

  it "当日の 10:00:01 を過ぎると、当日は選択肢から外れ、翌日の献立が出る" do
    create(:daily_menu, served_on: Date.new(2026, 12, 3), bento: create(:bento, name: "鮭の塩焼き弁当"))
    create(:daily_menu, served_on: Date.new(2026, 12, 4), bento: create(:bento, name: "油淋鶏と焼売の中華弁当"))

    travel_to Time.zone.local(2026, 12, 3, 10, 0, 1) do
      visit root_path

      expect(page).to have_css "h1", text: "2026年12月4日（金）の献立"
      options = find_field("提供日").all("option").map(&:text)
      expect(options.first).to eq "2026年12月4日（金）"
      expect(options).not_to include "2026年12月3日（木）"
      expect(page).to have_text "油淋鶏と焼売の中華弁当"
      expect(page).to have_no_text "鮭の塩焼き弁当"
    end
  end

  it "非販売の弁当の献立は出ない（販売中の弁当の献立は出る）" do
    salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese")
    hamburg = create(:bento, name: "デミグラスハンバーグ弁当", bento_type: "western", for_sale: false)
    create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 3))
    create(:daily_menu, bento: hamburg, served_on: Date.new(2026, 12, 3))

    travel_to Time.zone.local(2026, 12, 3, 9, 0, 0) do
      visit root_path

      expect(page).to have_text "鮭の塩焼き弁当"
      expect(page).to have_no_text "デミグラスハンバーグ弁当"
    end
  end

  describe "献立の詳細の評価の一覧のページ送り（10件ずつ）" do
    # 12/2 の献立の注文に、12/2 の 12:01、12:02、… と1分ずつあとに付いた評価を作る。コメントは「1件目の評価」の形
    # いちばん古い1件目だけ評価 1、ほかは評価 4
    def create_reviews(bento, count)
      past_menu = create(:daily_menu, bento: bento, served_on: Date.new(2026, 12, 2))
      (1..count).each do |number|
        create(:review, rating: number == 1 ? 1 : 4, comment: "#{number}件目の評価",
                        created_at: Time.zone.local(2026, 12, 2, 12, number, 0),
                        order: create(:order, daily_menu: past_menu, status: "received"))
      end
    end

    it "評価が10件のときは、全部が1ページに出て、ページ送りは出ない" do
      travel_to Time.zone.local(2026, 12, 3, 9, 0, 0)
      bento = create(:bento, name: "鮭の塩焼き弁当")
      daily_menu = create(:daily_menu, bento: bento, served_on: Date.new(2026, 12, 3))
      create_reviews(bento, 10)
      visit daily_menu_path(daily_menu)

      expect(page).to have_css "h2", text: "みんなの評価（10件）"
      within "section", text: "みんなの評価（10件）" do
        expect(all("li").map(&:text)).to eq [
          "★★★★☆\n10件目の評価", "★★★★☆\n9件目の評価", "★★★★☆\n8件目の評価", "★★★★☆\n7件目の評価",
          "★★★★☆\n6件目の評価", "★★★★☆\n5件目の評価", "★★★★☆\n4件目の評価", "★★★★☆\n3件目の評価",
          "★★★★☆\n2件目の評価", "★☆☆☆☆\n1件目の評価"
        ]
      end
      expect(page).to have_no_link "次へ ›"
      expect(page).to have_no_text "1 / 1 ページ"
    end

    describe "評価が11件のとき" do
      before do
        travel_to Time.zone.local(2026, 12, 3, 9, 0, 0)
        bento = create(:bento, name: "鮭の塩焼き弁当")
        create(:daily_menu, bento: bento, served_on: Date.new(2026, 12, 3))
        create_reviews(bento, 11)
        visit daily_menu_path(DailyMenu.find_by!(served_on: Date.new(2026, 12, 3)))
      end

      it "1ページ目に、新しい10件が出る。平均評価と件数は、全件（11件）の値" do
        # 平均は (4 × 10 + 1) ÷ 11 = 3.72…
        expect(page).to have_text "★★★★☆ 3.7（11件）"
        within "section", text: "みんなの評価（11件）" do
          expect(page).to have_text "1 / 2 ページ"
          expect(all("li").map(&:text)).to eq [
            "★★★★☆\n11件目の評価", "★★★★☆\n10件目の評価", "★★★★☆\n9件目の評価", "★★★★☆\n8件目の評価",
            "★★★★☆\n7件目の評価", "★★★★☆\n6件目の評価", "★★★★☆\n5件目の評価", "★★★★☆\n4件目の評価",
            "★★★★☆\n3件目の評価", "★★★★☆\n2件目の評価"
          ]
        end
      end

      it "「次へ ›」で2ページ目に移ると、いちばん古い1件だけが出る。平均評価と件数は、全件（11件）の値のまま" do
        click_link "次へ ›", exact: true

        expect(page).to have_text "2 / 2 ページ"
        expect(page).to have_current_path daily_menu_path(DailyMenu.find_by!(served_on: Date.new(2026, 12, 3)), page: 2)
        # 2ページ目の1件（評価 1）だけの値（★☆☆☆☆ 1.0（1件））にはならない
        expect(page).to have_text "★★★★☆ 3.7（11件）"
        within "section", text: "みんなの評価（11件）" do
          expect(all("li").map(&:text)).to eq ["★☆☆☆☆\n1件目の評価"]
        end
      end

      it "2ページ目の「‹ 前へ」で、1ページ目に戻る" do
        click_link "次へ ›", exact: true
        expect(page).to have_text "2 / 2 ページ"
        click_link "‹ 前へ", exact: true

        expect(page).to have_text "1 / 2 ページ"
        expect(page).to have_text "11件目の評価"
        # 評価 1 の「1件目の評価」は、2ページ目にしか無い
        expect(page).to have_no_text "★☆☆☆☆"
      end

      # ページを移ったあとに、画面の上（弁当の画像）ではなく、評価の一覧が見えるようにする
      it "ページ送りのリンクは、評価の一覧の位置（#reviews）へ移る" do
        daily_menu = DailyMenu.find_by!(served_on: Date.new(2026, 12, 3))

        expect(page).to have_link "次へ ›", href: daily_menu_path(daily_menu, page: 2, anchor: "reviews")
        expect(page).to have_css "section#reviews h2", text: "みんなの評価（11件）"

        click_link "次へ ›"

        expect(page).to have_link "‹ 前へ", href: daily_menu_path(daily_menu, page: 1, anchor: "reviews")
      end
    end
  end
end

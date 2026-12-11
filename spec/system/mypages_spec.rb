require "rails_helper"

RSpec.describe "マイページ" do
  describe "ログインしていないとき" do
    it "マイページは開けず、ログインの画面に移る" do
      visit mypage_path

      expect(page).to have_css "h1", text: "ログイン"
      expect(page).to have_current_path new_session_path
      expect(page).to have_text "ログインしてください"
    end

    it "ログインすると、献立の画面ではなく、開こうとしていたマイページに戻る" do
      create(:user, email: "taro@example.com", password: "user-password1")
      visit mypage_path

      expect(page).to have_css "h1", text: "ログイン"

      fill_in "メールアドレス", with: "taro@example.com"
      fill_in "パスワード", with: "user-password1"
      click_button "ログインする"

      expect(page).to have_css "h1", text: "マイページ"
      expect(page).to have_current_path mypage_path
    end

    it "タブバーの「マイページ」は出ない" do
      visit root_path

      expect(page).to have_css "h1", text: "献立"
      expect(page).to have_no_link "マイページ"
    end
  end

  it "タブバーの「マイページ」を押すと、マイページに移り、「マイページ」だけが現在地になる" do
    log_in_as_user
    click_link "マイページ", exact: true

    expect(page).to have_css "h1", text: "マイページ"
    expect(page).to have_current_path mypage_path
    expect(page).to have_css "a[aria-current='page']", text: "マイページ"
    expect(page).to have_css "a[aria-current='page']", count: 1
  end

  it "ユーザー情報に、自分の氏名・メールアドレス・電話番号が出る" do
    create(:user, name: "佐藤 花子", email: "hanako@example.com", phone_number: "08011112222")
    log_in_as_user
    visit mypage_path

    expect(page).to have_css "h2", text: "ユーザー情報"
    expect(find("dt", text: "氏名").sibling("dd")).to have_text "山田 太郎", exact: true
    expect(find("dt", text: "メールアドレス").sibling("dd")).to have_text "taro@example.com", exact: true
    expect(find("dt", text: "電話番号").sibling("dd")).to have_text "09012345678", exact: true
  end

  describe "注文履歴" do
    it "注文1件ごとに、提供日・弁当名・ステータス・個数・合計金額が出る" do
      user = log_in_as_user
      bento = create(:bento, name: "鮭の塩焼き弁当")
      daily_menu = create(:daily_menu, bento: bento, served_on: Date.new(2026, 12, 3))
      create(:order, user: user, daily_menu: daily_menu, quantity: 2, total_price: 1_296)
      visit mypage_path

      expect(page).to have_css "h2", text: "注文履歴"
      within "li", text: "鮭の塩焼き弁当" do
        expect(page).to have_text "2026年12月3日（木）"
        expect(page).to have_text "注文済"
        expect(page).to have_text "2個"
        expect(page).to have_text "¥1,296"
      end
    end

    it "提供日の新しい順に並び、同じ提供日は、あとから注文したものが上に出る（注文した順ではない）" do
      user = log_in_as_user
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese")
      healthy = create(:bento, name: "雑穀米と鶏むね肉のヘルシー弁当", bento_type: "healthy")
      hamburg = create(:bento, name: "デミグラスハンバーグ弁当", bento_type: "western")
      chinese = create(:bento, name: "油淋鶏と焼売の中華弁当", bento_type: "chinese")
      create(:order, user: user, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3), bento: salmon))
      create(:order, user: user, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 7), bento: healthy))
      create(:order, user: user, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 1), bento: hamburg))
      create(:order, user: user, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3), bento: chinese))
      visit mypage_path

      expect(page).to have_text(/雑穀米と鶏むね肉のヘルシー弁当.*油淋鶏と焼売の中華弁当.*鮭の塩焼き弁当.*デミグラスハンバーグ弁当/m)
    end

    it "ほかの利用者の注文は出ない（自分の注文は出る）" do
      user = log_in_as_user
      salmon = create(:bento, name: "鮭の塩焼き弁当")
      hamburg = create(:bento, name: "デミグラスハンバーグ弁当")
      create(:order, user: user, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3), bento: salmon))
      create(:order, user: create(:user, email: "hanako@example.com"),
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 4), bento: hamburg))
      visit mypage_path

      expect(page).to have_text "鮭の塩焼き弁当"
      expect(page).to have_no_text "デミグラスハンバーグ弁当"
    end

    it "定期注文由来の注文には「定期」が出て、手動注文には出ない" do
      user = log_in_as_user
      healthy = create(:bento, name: "雑穀米と鶏むね肉のヘルシー弁当")
      salmon = create(:bento, name: "鮭の塩焼き弁当")
      create(:order, user: user, subscription: create(:subscription, user: user),
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 7), bento: healthy))
      create(:order, user: user, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3), bento: salmon))
      visit mypage_path

      # タブバーに「定期注文」があるので、カードの中の文字で確かめる
      expect(find("li", text: "雑穀米と鶏むね肉のヘルシー弁当")).to have_text "定期"
      expect(find("li", text: "鮭の塩焼き弁当")).to have_no_text "定期"
    end

    it "受取済・キャンセル済の注文も、そのステータスの名前で出る" do
      user = log_in_as_user
      hamburg = create(:bento, name: "デミグラスハンバーグ弁当")
      chinese = create(:bento, name: "油淋鶏と焼売の中華弁当")
      create(:order, user: user, status: "received",
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 1), bento: hamburg))
      create(:order, user: user, status: "canceled",
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 2), bento: chinese))
      visit mypage_path

      expect(find("li", text: "デミグラスハンバーグ弁当")).to have_text "受取済"
      expect(find("li", text: "油淋鶏と焼売の中華弁当")).to have_text "キャンセル済"
    end

    it "カードを押すと、その注文の注文詳細に移り、「‹ マイページへ」でマイページに戻る" do
      user = log_in_as_user
      salmon = create(:bento, name: "鮭の塩焼き弁当")
      hamburg = create(:bento, name: "デミグラスハンバーグ弁当")
      order = create(:order, user: user, delivery_address: "渋谷区神南1-2-3 ○○ビル 5F",
                             daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3), bento: salmon))
      create(:order, user: user, delivery_address: "渋谷区道玄坂2-1-1",
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 4), bento: hamburg))
      visit mypage_path
      click_link "鮭の塩焼き弁当"

      expect(page).to have_css "h1", text: "注文詳細"
      expect(page).to have_current_path order_path(order)
      expect(page).to have_text "渋谷区神南1-2-3 ○○ビル 5F"

      click_link "‹ マイページへ", exact: true

      expect(page).to have_css "h1", text: "マイページ"
      expect(page).to have_current_path mypage_path
    end

    it "注文が無いときは、「注文はまだありません」と、献立一覧へのリンクが出る" do
      log_in_as_user
      visit mypage_path

      expect(page).to have_css "h2", text: "注文履歴"
      expect(page).to have_text "注文はまだありません"

      click_link "献立を見る", exact: true

      expect(page).to have_css "h1", text: "献立"
      expect(page).to have_current_path root_path
    end

    describe "ページ送り（10件ずつ）" do
      # 提供日が 12/1 〜 12/(件数) の注文を、1日に1件ずつ作る。弁当名は「12月1日の弁当」の形
      def create_daily_orders(user, count)
        (1..count).each do |day|
          daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, day),
                                           bento: create(:bento, name: "12月#{day}日の弁当"))
          create(:order, user: user, daily_menu: daily_menu)
        end
      end

      it "注文が10件のときは、全部が1ページに出て、ページ送りは出ない" do
        user = log_in_as_user
        create_daily_orders(user, 10)
        visit mypage_path

        expect(page).to have_text "12月10日の弁当"
        expect(page).to have_text "12月1日の弁当"
        expect(page).to have_no_link "次へ ›"
      end

      it "注文が11件のときは、新しい10件が出て、「次へ ›」で2ページ目に移ると、いちばん古い1件だけが出る" do
        user = log_in_as_user
        create_daily_orders(user, 11)
        visit mypage_path

        expect(page).to have_text "1 / 2 ページ"
        expect(page).to have_text "12月11日の弁当"
        expect(page).to have_text "12月2日の弁当"
        expect(page).to have_no_text "12月1日の弁当"

        click_link "次へ ›", exact: true

        expect(page).to have_text "2 / 2 ページ"
        expect(page).to have_current_path mypage_path(page: 2)
        expect(page).to have_text "12月1日の弁当"
        expect(page).to have_no_text "12月2日の弁当"
      end
    end
  end

  describe "2026/12/03（木）9:00 に、注文の入力から 12/3 の「鮭の塩焼き弁当」（600円）を2個注文したあと" do
    before do
      travel_to Time.zone.local(2026, 12, 3, 9, 0, 0)
      bento = create(:bento, name: "鮭の塩焼き弁当", price: 600)
      daily_menu = create(:daily_menu, bento: bento, served_on: Date.new(2026, 12, 3), capacity: 10)
      create(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500041")
      log_in_as_user
      visit new_daily_menu_order_path(daily_menu)
      choose "2個"
      select "渋谷区神南一丁目（150-0041）", from: "配達エリア"
      fill_in "配達先住所", with: "渋谷区神南1-2-3 ○○ビル 5F"
      accept_confirm { click_button "注文する" }
    end

    it "タブバーの「マイページ」を押すと、注文履歴にその注文が出る" do
      expect(page).to have_text "注文を受け付けました"

      click_link "マイページ", exact: true

      expect(page).to have_css "h1", text: "マイページ"
      # 合計金額は、小計 1,200円（600円 × 2個）＋ 消費税 96円
      within "li", text: "鮭の塩焼き弁当" do
        expect(page).to have_text "2026年12月3日（木）"
        expect(page).to have_text "注文済"
        expect(page).to have_text "2個"
        expect(page).to have_text "¥1,296"
      end
    end
  end
end

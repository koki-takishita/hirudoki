require "rails_helper"

RSpec.describe "利用者の一覧・詳細" do
  context "ログインしていないとき" do
    it "利用者の一覧を開けず、ログインの画面に移る" do
      visit admin_users_path

      expect(page).to have_current_path new_admin_session_path
      expect(page).to have_text "ログインしてください"
    end

    it "利用者の詳細を開けず、ログインの画面に移る" do
      user = create(:user, name: "山田 太郎")

      visit admin_user_path(user)

      expect(page).to have_current_path new_admin_session_path
      expect(page).to have_text "ログインしてください"
      expect(page).to have_no_text "山田 太郎"
    end
  end

  context "管理者ではなく、利用者としてログインしているとき" do
    it "利用者の一覧を開けず、管理者ログインの画面に移る" do
      log_in_as_user

      visit admin_users_path

      expect(page).to have_current_path new_admin_session_path
      expect(page).to have_text "ログインしてください"
      expect(page).to have_no_text "taro@example.com"
    end
  end

  context "ログインしているとき" do
    it "利用者が1人もいないと、一覧に「利用者はまだ登録されていません」と出る" do
      log_in_as_admin
      click_link "利用者", exact: true

      expect(page).to have_css "h1", text: "利用者"
      expect(page).to have_text "利用者はまだ登録されていません"
    end

    it "一覧に、利用者が登録日の新しい順に、氏名・メールアドレス・電話番号・登録日つきで出る" do
      create(:user, name: "山田 太郎", email: "taro@example.com", phone_number: "09012345678",
                    created_at: Time.zone.local(2026, 11, 20, 12, 0))
      create(:user, name: "森 千尋", email: "chihiro@example.com", phone_number: "09088990011",
                    created_at: Time.zone.local(2026, 12, 4, 12, 0))
      create(:user, name: "佐藤 花子", email: "hanako@example.com", phone_number: "08098765432",
                    created_at: Time.zone.local(2026, 11, 21, 12, 0))
      log_in_as_admin
      click_link "利用者", exact: true

      expect(page).to have_css "h1", text: "利用者"
      expect(page).to have_text(/森 千尋.*佐藤 花子.*山田 太郎/m)
      within "tr", text: "山田 太郎" do
        expect(page).to have_css "td", exact_text: "taro@example.com"
        expect(page).to have_css "td", exact_text: "09012345678"
        expect(page).to have_css "td", exact_text: "2026年11月20日"
      end
    end

    it "同じ日時に登録された利用者は、あとから登録されたほうが上に出る" do
      create(:user, name: "先に登録した人", created_at: Time.zone.local(2026, 12, 1, 9, 0))
      create(:user, name: "あとから登録した人", created_at: Time.zone.local(2026, 12, 1, 9, 0))
      log_in_as_admin
      click_link "利用者", exact: true

      expect(page).to have_css "h1", text: "利用者"
      expect(page).to have_text(/あとから登録した人.*先に登録した人/m)
    end

    it "21人いると、1ページ目に20人が出て、「次へ」で残りの1人が出る" do
      # 登録日の新しい順に並ぶので、21日に登録した 21 番が先頭、1日に登録した 01 番が最後
      (1..21).each do |number|
        create(:user, name: format("利用者%02d", number), created_at: Time.zone.local(2026, 11, number, 12, 0))
      end
      log_in_as_admin
      click_link "利用者", exact: true
      expect(page).to have_text "1 / 2 ページ"
      expect(page).to have_text "利用者02"
      expect(page).to have_no_text "利用者01"
      click_link "次へ ›", exact: true

      expect(page).to have_text "2 / 2 ページ"
      expect(page).to have_text "利用者01"
      expect(page).to have_no_text "利用者02"
    end

    it "20人ちょうどのときは、ページ送りが出ない" do
      (1..20).each do |number|
        create(:user, name: format("利用者%02d", number), created_at: Time.zone.local(2026, 11, number, 12, 0))
      end
      log_in_as_admin
      click_link "利用者", exact: true

      expect(page).to have_text "利用者01"
      expect(page).to have_no_text "ページ"
    end

    it "登録日は、一覧でも詳細でも、日本時間の日付で、月と日を 0 で埋めずに出る" do
      # 日本時間の 2027/1/1 8:59 は、UTC では 2026/12/31 23:59
      create(:user, name: "山田 太郎", created_at: Time.zone.local(2027, 1, 1, 8, 59))
      log_in_as_admin
      click_link "利用者", exact: true

      expect(page).to have_css "h1", text: "利用者"
      expect(page).to have_css "td", exact_text: "2027年1月1日"

      click_link "山田 太郎", exact: true

      expect(page).to have_css "h1", text: "山田 太郎"
      expect(page).to have_css "dd", exact_text: "2027年1月1日"
    end

    it "一覧の氏名を押すと、その利用者の登録情報が出て、一覧へ戻れる" do
      create(:user, name: "佐藤 花子", email: "hanako@example.com", phone_number: "08098765432",
                    created_at: Time.zone.local(2026, 11, 21, 12, 0))
      create(:user, name: "山田 太郎", email: "taro@example.com", phone_number: "09012345678",
                    created_at: Time.zone.local(2026, 11, 20, 12, 0))
      log_in_as_admin
      click_link "利用者", exact: true
      expect(page).to have_css "h1", text: "利用者"
      click_link "山田 太郎", exact: true

      expect(page).to have_css "h1", text: "山田 太郎"
      expect(page).to have_css "dd", exact_text: "taro@example.com"
      expect(page).to have_css "dd", exact_text: "09012345678"
      expect(page).to have_css "dd", exact_text: "2026年11月20日"
      expect(page).to have_no_text "hanako@example.com"

      click_link "‹ 利用者の一覧へ", exact: true

      expect(page).to have_css "h1", exact_text: "利用者"
      expect(page).to have_text "佐藤 花子"
    end
  end

  context "利用者の詳細で請求金額を見るとき" do
    before { travel_to Time.zone.local(2026, 12, 10, 12, 0, 0) }

    it "一覧の氏名を押すと、今月の請求金額と、提供日が今月の注文の内訳が出る" do
      user = create(:user, name: "山田 太郎")
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese")
      create(:order, user: user, quantity: 2, total_price: 1296,
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 1), bento: salmon))
      create(:order, user: user, total_price: 648,
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 11, 30), bento: salmon))
      log_in_as_admin
      click_link "利用者", exact: true
      expect(page).to have_css "h1", text: "利用者"
      click_link "山田 太郎", exact: true

      expect(page).to have_text "2026年12月の請求金額：¥1,296"
      expect(page).to have_field "対象月", with: "2026-12"
      expect(page).to have_css "tbody tr", text: "2026年12月1日（火） 鮭の塩焼き弁当 2 注文済 ¥1,296"
      expect(page).to have_no_text "2026年11月30日"
    end

    it "対象月を先月に変えて「表示する」を押すと、先月の請求金額と内訳に変わる" do
      user = create(:user, name: "山田 太郎")
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese")
      create(:order, user: user, total_price: 1296,
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 1), bento: salmon))
      create(:order, user: user, status: "received", total_price: 648,
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 11, 30), bento: salmon))
      log_in_as_admin
      visit admin_user_path(user)
      expect(page).to have_text "2026年12月の請求金額：¥1,296"
      # 月の入力欄は、キーで打つとブラウザの言語で打つ順が変わるので、値を直接入れる
      page.execute_script(%(document.querySelector("input[name='month']").value = "2026-11"))
      click_button "表示する"

      expect(page).to have_text "2026年11月の請求金額：¥648"
      expect(page).to have_field "対象月", with: "2026-11"
      expect(page).to have_css "tbody tr", text: "2026年11月30日（月） 鮭の塩焼き弁当 1 受取済 ¥648"
      expect(page).to have_no_text "2026年12月1日"
    end

    it "キャンセル済みの注文は内訳に出るが、請求額は ¥0 で、請求金額に入らない" do
      user = create(:user)
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese")
      hamburg = create(:bento, name: "デミグラスハンバーグ弁当", bento_type: "western")
      create(:order, user: user, status: "canceled", quantity: 2, total_price: 1296,
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 1), bento: salmon))
      create(:order, user: user, status: "ordered", total_price: 734,
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 1), bento: hamburg))
      log_in_as_admin
      visit admin_user_path(user)

      expect(page).to have_text "2026年12月の請求金額：¥734"
      expect(page).to have_css "tbody tr", text: "鮭の塩焼き弁当 2 キャンセル済 ¥0"
      expect(page).to have_css "tbody tr", text: "デミグラスハンバーグ弁当 1 注文済 ¥734"
    end

    it "内訳は提供日の早い順に並び、定期注文由来の注文には「定期」と出る" do
      user = create(:user)
      healthy = create(:bento, name: "十六穀米と蒸し鶏のヘルシー弁当", bento_type: "healthy")
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese")
      create(:order, user: user, quantity: 2, unit_discount: 50, total_price: 1231,
                     subscription: create(:subscription, user: user, bento_type: "healthy"),
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 7), bento: healthy))
      create(:order, user: user, total_price: 648,
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3), bento: salmon))
      log_in_as_admin
      visit admin_user_path(user)

      expect(page).to have_text "2026年12月の請求金額：¥1,879"
      expect(page).to have_text(/12月3日（木） 鮭の塩焼き弁当.*12月7日（月） 十六穀米と蒸し鶏のヘルシー弁当 定期 2 注文済 ¥1,231/m)
    end

    it "同じ提供日の注文は、注文した順に並ぶ" do
      user = create(:user)
      hamburg_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3),
                                         bento: create(:bento, name: "デミグラスハンバーグ弁当", bento_type: "western"))
      salmon_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3),
                                        bento: create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese"))
      create(:order, user: user, total_price: 648, daily_menu: salmon_menu)
      create(:order, user: user, total_price: 734, daily_menu: hamburg_menu)
      log_in_as_admin
      visit admin_user_path(user)

      expect(page).to have_text(/鮭の塩焼き弁当 1 注文済 ¥648.*デミグラスハンバーグ弁当 1 注文済 ¥734/m)
    end

    it "その月の注文が無いと、請求金額は ¥0 で、「この月の注文はありません」と出る" do
      user = create(:user)
      create(:order, user: create(:user, email: "hanako@example.com"), total_price: 648,
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 1)))
      log_in_as_admin
      visit admin_user_path(user)

      expect(page).to have_text "2026年12月の請求金額：¥0"
      expect(page).to have_text "この月の注文はありません"
      expect(page).to have_no_css "tbody tr"
      expect(page).to have_text "月を選べないときは、「2026-12」の形で入力してください"
      expect(page).to have_text "提供日が対象月の注文のうち、キャンセル済みを除いた合計金額の合算です"
    end

    it "対象月が「2026-12」の形でない値・存在しない月のときは、エラーの画面にならず、今月を出す" do
      user = create(:user)
      log_in_as_admin

      %w[abc 2026-13 2026-00 2026-11abc 99999-01].each do |month|
        visit admin_user_path(user, month: month)

        expect(page).to have_text "2026年12月の請求金額：¥0"
        expect(page).to have_field "対象月", with: "2026-12"
      end
    end
  end
end

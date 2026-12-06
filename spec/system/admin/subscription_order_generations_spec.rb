require "rails_helper"

# 2026/12/7 は月曜日
RSpec.describe "定期注文の生成" do
  before { travel_to Time.zone.local(2026, 12, 7, 9, 0, 0) }

  context "ログインしていないとき" do
    it "定期注文の生成を開けず、ログインの画面に移る" do
      visit new_admin_subscription_order_generation_path

      expect(page).to have_current_path new_admin_session_path
      expect(page).to have_text "ログインしてください"
    end
  end

  context "管理者ではなく、利用者としてログインしているとき" do
    it "定期注文の生成を開けず、管理者ログインの画面に移る" do
      log_in_as_user

      visit new_admin_subscription_order_generation_path

      expect(page).to have_current_path new_admin_session_path
      expect(page).to have_text "ログインしてください"
    end
  end

  context "ログインしているとき" do
    it "サイドバーの「定期注文の生成」を押すと、空の対象日の欄と「生成する」が出る" do
      log_in_as_admin
      click_link "定期注文の生成", exact: true

      expect(page).to have_css "h1", text: "定期注文の生成"
      expect(page).to have_field "対象日", with: ""
      expect(page).to have_text "当日〜14日先まで。当日は 10:00 を過ぎると指定できません"
      expect(page).to have_button "生成する"
      expect(page).to have_no_text "生成結果"
    end

    it "対象日を入れて「生成する」を押すと、生成した件数と、スキップした設定の利用者名・理由が出る" do
      create(:daily_menu, served_on: Date.new(2026, 12, 7), bento: create(:bento, bento_type: "japanese"))
      create(:subscription, day_of_week: 1, bento_type: "japanese", user: create(:user, name: "山田 太郎"))
      create(:subscription, day_of_week: 1, bento_type: "chinese", user: create(:user, name: "佐藤 花子"))
      inactive = create(:subscription, day_of_week: 1, bento_type: "japanese", user: create(:user, name: "鈴木 一郎"))
      inactive.delivery_area.update!(active: false)
      log_in_as_admin
      click_link "定期注文の生成", exact: true
      fill_in "対象日", with: Date.new(2026, 12, 7)
      click_button "生成する"

      expect(page).to have_css "h2", text: "2026年12月7日（月）の生成結果"
      expect(page).to have_text "生成した注文：1 件　／　スキップした設定：2 件"
      expect(page).to have_css "tbody tr", text: "佐藤 花子 設定した弁当タイプの献立がありません"
      expect(page).to have_css "tbody tr", text: "鈴木 一郎 配達エリアが無効です"
      expect(page).to have_field "対象日", with: "2026-12-07"
      expect(Order.count).to eq 1
    end

    it "同じ対象日でもう一度生成すると、0件になり、「すでに生成済みです」と出る" do
      create(:daily_menu, served_on: Date.new(2026, 12, 7))
      create(:subscription, day_of_week: 1, user: create(:user, name: "山田 太郎"))
      log_in_as_admin
      visit new_admin_subscription_order_generation_path
      fill_in "対象日", with: Date.new(2026, 12, 7)
      click_button "生成する"
      expect(page).to have_text "生成した注文：1 件　／　スキップした設定：0 件"
      expect(page).to have_no_table

      click_button "生成する"

      expect(page).to have_text "生成した注文：0 件　／　スキップした設定：1 件"
      expect(page).to have_css "tbody tr", text: "山田 太郎 すでに生成済みです"
      expect(Order.count).to eq 1
    end

    it "その日に 2個の注文がある利用者の、2個の設定は「合計個数が3個を超えます」でスキップされる" do
      daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 7))
      user = create(:user, name: "高橋 美咲")
      create(:order, user: user, daily_menu: daily_menu, quantity: 2)
      create(:subscription, day_of_week: 1, quantity: 2, user: user)
      log_in_as_admin
      visit new_admin_subscription_order_generation_path
      fill_in "対象日", with: Date.new(2026, 12, 7)
      click_button "生成する"

      expect(page).to have_css "tbody tr", text: "高橋 美咲 生成すると、対象日の注文の合計個数が3個を超えます"
      expect(Order.count).to eq 1
    end

    it "土曜を指定すると、「生成した注文：0 件」と「土曜・日曜は生成しません」が出る" do
      log_in_as_admin
      visit new_admin_subscription_order_generation_path
      fill_in "対象日", with: Date.new(2026, 12, 12)
      click_button "生成する"

      expect(page).to have_css "h2", text: "2026年12月12日（土）の生成結果"
      expect(page).to have_text "生成した注文：0 件"
      expect(page).to have_text "土曜・日曜は生成しません"
      expect(page).to have_no_text "スキップした設定"
    end

    it "対象日を入れずに「生成する」を押すと、エラーが出て、結果は出ない" do
      log_in_as_admin
      visit new_admin_subscription_order_generation_path
      click_button "生成する"

      expect(page).to have_css ".field-error", text: "対象日を入力してください"
      expect(page).to have_no_text "生成結果"
    end

    it "15日先を指定すると、エラーが出て、何も生成されない。対象日の欄には、指定した日付が残る" do
      create(:daily_menu, served_on: Date.new(2026, 12, 22), bento: create(:bento, bento_type: "japanese"))
      create(:subscription, day_of_week: 2)
      log_in_as_admin
      visit new_admin_subscription_order_generation_path
      fill_in "対象日", with: Date.new(2026, 12, 22)
      click_button "生成する"

      expect(page).to have_css ".field-error", text: "対象日は、当日〜14日先の日付を指定してください"
      expect(page).to have_field "対象日", with: "2026-12-22"
      expect(Order.count).to eq 0
    end

    # 15日先の例と分けている。同じ画面で続けて送ると、エラーの文が同じなので、前の画面の文を見て先へ進んでしまう
    it "昨日を指定すると、エラーが出る" do
      log_in_as_admin
      visit new_admin_subscription_order_generation_path
      fill_in "対象日", with: Date.new(2026, 12, 6)
      click_button "生成する"

      expect(page).to have_css ".field-error", text: "対象日は、当日〜14日先の日付を指定してください"
      expect(page).to have_no_text "生成結果"
    end

    it "10:00 を過ぎたあとに当日を指定すると、エラーが出て、何も生成されない" do
      create(:daily_menu, served_on: Date.new(2026, 12, 7))
      create(:subscription, day_of_week: 1)
      log_in_as_admin
      visit new_admin_subscription_order_generation_path
      fill_in "対象日", with: Date.new(2026, 12, 7)
      travel_to Time.zone.local(2026, 12, 7, 10, 0, 1)
      click_button "生成する"

      expect(page).to have_css ".field-error", text: "本日分は 10:00 を過ぎたため、指定できません"
      expect(Order.count).to eq 0
    end

    it "生成した注文は、利用者の注文詳細に「定期」と割引つきで出る" do
      create(:daily_menu, served_on: Date.new(2026, 12, 7), bento: create(:bento, name: "鮭の塩焼き弁当", price: 600))
      user = log_in_as_user
      create(:subscription, day_of_week: 1, quantity: 2, user: user)
      log_in_as_admin
      visit new_admin_subscription_order_generation_path
      fill_in "対象日", with: Date.new(2026, 12, 7)
      click_button "生成する"
      expect(page).to have_text "生成した注文：1 件"

      visit order_path(Order.sole)

      expect(page).to have_text "鮭の塩焼き弁当"
      expect(page).to have_css ".subscription-badge", text: "定期"
      expect(page).to have_text "−¥50"
      # (600 − 50) × 2 ＝ 1,100、消費税 88
      expect(page).to have_text "¥1,188"
    end
  end
end

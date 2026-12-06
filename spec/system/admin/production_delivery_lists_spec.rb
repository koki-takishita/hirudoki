require "rails_helper"

RSpec.describe "製造・配達リスト" do
  before { travel_to Time.zone.local(2026, 12, 3, 9, 0, 0) }

  context "ログインしていないとき" do
    it "製造・配達リストを開けず、ログインの画面に移る" do
      visit admin_production_delivery_list_path

      expect(page).to have_current_path new_admin_session_path
      expect(page).to have_text "ログインしてください"
    end
  end

  context "管理者ではなく、利用者としてログインしているとき" do
    it "製造・配達リストを開けず、管理者ログインの画面に移る" do
      log_in_as_user

      visit admin_production_delivery_list_path

      expect(page).to have_current_path new_admin_session_path
      expect(page).to have_text "ログインしてください"
    end
  end

  context "ログインしているとき" do
    it "サイドバーの「製造・配達リスト」を押すと、今日の弁当ごとの合計個数と、注文ごとの配達先が出る" do
      salmon_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3),
                                        bento: create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese"))
      jinnan = create(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500041")
      taro = create(:user, name: "山田 太郎", phone_number: "09012345678")
      hanako = create(:user, name: "佐藤 花子", phone_number: "08098765432")
      create(:order, user: taro, daily_menu: salmon_menu, delivery_area: jinnan, quantity: 2,
                     delivery_address: "渋谷区神南1-2-3 ○○ビル 5F")
      create(:order, user: hanako, daily_menu: salmon_menu, delivery_area: jinnan, quantity: 1, status: "received",
                     delivery_address: "渋谷区神南1-4-8 △△ビル 3F")
      log_in_as_admin
      click_link "製造・配達リスト", exact: true

      expect(page).to have_css "h1", text: "製造・配達リスト"
      expect(page).to have_field "日付", with: "2026-12-03"
      expect(page).to have_text "2026年12月3日（木）"
      # 注文済 2個 ＋ 受取済 1個 ＝ 3個
      expect(page).to have_css "tbody tr", text: "鮭の塩焼き弁当 和食 3"
      expect(page).to have_css "tbody tr", text: "渋谷区神南一丁目 渋谷区神南1-2-3 ○○ビル 5F 山田 太郎 09012345678 鮭の塩焼き弁当 2"
      expect(page).to have_css "tbody tr", text: "渋谷区神南一丁目 渋谷区神南1-4-8 △△ビル 3F 佐藤 花子 08098765432 鮭の塩焼き弁当 1"
    end

    it "日付を別の日に変えて「表示する」を押すと、その日の製造の表と配達の表に変わる" do
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese")
      hamburg = create(:bento, name: "デミグラスハンバーグ弁当", bento_type: "western")
      create(:order, quantity: 2, delivery_address: "渋谷区神南1-2-3",
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3), bento: salmon))
      create(:order, quantity: 3, delivery_address: "渋谷区宇田川町2-1",
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 4), bento: hamburg))
      log_in_as_admin
      visit admin_production_delivery_list_path
      expect(page).to have_css "tbody tr", text: "鮭の塩焼き弁当 和食 2"
      fill_in "日付", with: Date.new(2026, 12, 4)
      click_button "表示する"

      expect(page).to have_text "2026年12月4日（金）"
      expect(page).to have_field "日付", with: "2026-12-04"
      expect(page).to have_css "tbody tr", text: "デミグラスハンバーグ弁当 洋食 3"
      expect(page).to have_css "tbody tr", text: "渋谷区宇田川町2-1"
      expect(page).to have_no_text "鮭の塩焼き弁当"
      expect(page).to have_no_text "渋谷区神南1-2-3"
    end

    it "キャンセル済みの注文は、製造の合計個数に入らず、配達の表にも出ない" do
      salmon_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3),
                                        bento: create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese"))
      create(:order, daily_menu: salmon_menu, quantity: 2, delivery_address: "渋谷区神南1-2-3")
      create(:order, daily_menu: salmon_menu, quantity: 3, status: "canceled", delivery_address: "渋谷区神南1-9-7")
      log_in_as_admin
      visit admin_production_delivery_list_path

      expect(page).to have_css "tbody tr", text: "鮭の塩焼き弁当 和食 2"
      expect(page).to have_text "渋谷区神南1-2-3"
      expect(page).to have_no_text "渋谷区神南1-9-7"
    end

    it "製造の表は弁当の表示順に並び、注文が無い献立は 0 と出る" do
      create(:daily_menu, served_on: Date.new(2026, 12, 3),
                          bento: create(:bento, name: "デミグラスハンバーグ弁当", bento_type: "western", position: 20))
      salmon_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3),
                                        bento: create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese", position: 10))
      create(:order, daily_menu: salmon_menu, quantity: 1)
      log_in_as_admin
      visit admin_production_delivery_list_path

      expect(page).to have_text(/鮭の塩焼き弁当 和食 1.*デミグラスハンバーグ弁当 洋食 0/m)
    end

    it "配達の表は、配達エリアの郵便番号の小さい順に並び、同じエリアの中は配達先住所の順に並ぶ" do
      salmon_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3))
      udagawa = create(:delivery_area, name: "渋谷区宇田川町", postal_code: "1500042")
      jinnan = create(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500041")
      create(:order, daily_menu: salmon_menu, delivery_area: udagawa, delivery_address: "渋谷区宇田川町2-1")
      create(:order, daily_menu: salmon_menu, delivery_area: jinnan, delivery_address: "渋谷区神南1-4-8")
      create(:order, daily_menu: salmon_menu, delivery_area: jinnan, delivery_address: "渋谷区神南1-2-3")
      log_in_as_admin
      visit admin_production_delivery_list_path

      expect(page).to have_text(/渋谷区神南1-2-3.*渋谷区神南1-4-8.*渋谷区宇田川町2-1/m)
    end

    it "注文のあとに無効になった配達エリアの注文も、配達の表に出る" do
      closed_area = create(:delivery_area, name: "渋谷区宇田川町", active: false)
      create(:order, delivery_area: closed_area, delivery_address: "渋谷区宇田川町2-1",
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))
      log_in_as_admin
      visit admin_production_delivery_list_path

      expect(page).to have_css "tbody tr", text: "渋谷区宇田川町 渋谷区宇田川町2-1"
    end

    it "献立が無い日は「この日の献立はありません」「この日の配達はありません」と出る" do
      create(:order, delivery_address: "渋谷区神南1-2-3",
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 4)))
      log_in_as_admin
      visit admin_production_delivery_list_path

      expect(page).to have_text "2026年12月3日（木）"
      expect(page).to have_text "この日の献立はありません"
      expect(page).to have_text "この日の配達はありません"
      expect(page).to have_no_text "渋谷区神南1-2-3"
    end

    it "日付が読めない値のときは、今日のリストが出る" do
      create(:order, delivery_address: "渋谷区神南1-2-3",
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))
      log_in_as_admin
      visit admin_production_delivery_list_path(date: "2026-02-30")

      expect(page).to have_text "2026年12月3日（木）"
      expect(page).to have_field "日付", with: "2026-12-03"
      expect(page).to have_text "渋谷区神南1-2-3"
    end
  end

  context "配達が1ページの件数（20件）を超えるとき" do
    it "1ページ目に20件が出て、「次へ」を押すと残りの1件が出る。製造の表は変わらない" do
      salmon_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3),
                                        bento: create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese"))
      # 配達先住所の順に並ぶので、番地 01〜21 の順に出る
      (1..21).each do |number|
        create(:order, daily_menu: salmon_menu, delivery_address: format("渋谷区神南1-%02d", number))
      end
      log_in_as_admin
      visit admin_production_delivery_list_path
      expect(page).to have_text "1 / 2 ページ"
      expect(page).to have_text "渋谷区神南1-20"
      expect(page).to have_no_text "渋谷区神南1-21"
      click_link "次へ ›", exact: true

      expect(page).to have_text "2 / 2 ページ"
      expect(page).to have_css "tbody tr", text: "鮭の塩焼き弁当 和食 21"
      expect(page).to have_text "渋谷区神南1-21"
      expect(page).to have_no_text "渋谷区神南1-20"
    end

    it "1ページ目に「前へ」のリンクは無く、最後のページに「次へ」のリンクは無い。「前へ」で前のページに戻れる" do
      salmon_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3))
      (1..21).each do |number|
        create(:order, daily_menu: salmon_menu, delivery_address: format("渋谷区神南1-%02d", number))
      end
      log_in_as_admin
      visit admin_production_delivery_list_path
      expect(page).to have_link "次へ ›"
      expect(page).to have_no_link "‹ 前へ"
      click_link "次へ ›", exact: true
      expect(page).to have_text "2 / 2 ページ"
      expect(page).to have_no_link "次へ ›"
      click_link "‹ 前へ", exact: true

      expect(page).to have_text "1 / 2 ページ"
      expect(page).to have_text "渋谷区神南1-01"
    end

    it "別の日の2ページ目でも、日付はそのままで、その日の続きが出る" do
      hamburg_menu = create(:daily_menu, served_on: Date.new(2026, 12, 4),
                                         bento: create(:bento, name: "デミグラスハンバーグ弁当", bento_type: "western"))
      (1..21).each do |number|
        create(:order, daily_menu: hamburg_menu, delivery_address: format("渋谷区宇田川町%02d", number))
      end
      log_in_as_admin
      visit admin_production_delivery_list_path(date: "2026-12-04")
      expect(page).to have_text "1 / 2 ページ"
      click_link "次へ ›", exact: true

      expect(page).to have_text "2 / 2 ページ"
      expect(page).to have_text "2026年12月4日（金）"
      expect(page).to have_text "渋谷区宇田川町21"
    end

    it "配達がちょうど20件の日は、ページ送りが出ない" do
      salmon_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3))
      (1..20).each do |number|
        create(:order, daily_menu: salmon_menu, delivery_address: format("渋谷区神南1-%02d", number))
      end
      log_in_as_admin
      visit admin_production_delivery_list_path

      expect(page).to have_text "渋谷区神南1-20"
      expect(page).to have_no_text "ページ"
    end

    it "最後のページより大きいページを開くと、配達の行は出ず、「前へ」で最後のページに戻れる" do
      salmon_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3))
      (1..21).each do |number|
        create(:order, daily_menu: salmon_menu, delivery_address: format("渋谷区神南1-%02d", number))
      end
      log_in_as_admin
      visit admin_production_delivery_list_path(page: 3)
      expect(page).to have_text "3 / 2 ページ"
      expect(page).to have_no_text "渋谷区神南1-"
      click_link "‹ 前へ", exact: true

      expect(page).to have_text "2 / 2 ページ"
      expect(page).to have_text "渋谷区神南1-21"
    end

    it "ページが数字でないときは、1ページ目が出る" do
      salmon_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3))
      (1..21).each do |number|
        create(:order, daily_menu: salmon_menu, delivery_address: format("渋谷区神南1-%02d", number))
      end
      log_in_as_admin
      visit admin_production_delivery_list_path(page: "abc")

      expect(page).to have_text "1 / 2 ページ"
      expect(page).to have_text "渋谷区神南1-01"
    end
  end
end

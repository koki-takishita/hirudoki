require "rails_helper"

RSpec.describe "注文の管理" do
  context "ログインしていないとき" do
    it "注文の一覧を開けず、ログインの画面に移る" do
      visit admin_orders_path

      expect(page).to have_current_path new_admin_session_path
      expect(page).to have_text "ログインしてください"
    end

    it "注文の詳細を開けず、ログインの画面に移る" do
      order = create(:order, delivery_address: "渋谷区神南1-2-3")

      visit admin_order_path(order)

      expect(page).to have_current_path new_admin_session_path
      expect(page).to have_text "ログインしてください"
      expect(page).to have_no_text "渋谷区神南1-2-3"
    end
  end

  context "管理者ではなく、利用者としてログインしているとき" do
    it "注文の一覧を開けず、管理者ログインの画面に移る" do
      user = log_in_as_user
      create(:order, user: user, delivery_address: "渋谷区神南1-2-3")

      visit admin_orders_path

      expect(page).to have_current_path new_admin_session_path
      expect(page).to have_text "ログインしてください"
    end

    it "自分の注文でも、管理画面の注文の詳細は開けず、管理者ログインの画面に移る" do
      user = log_in_as_user
      order = create(:order, user: user, delivery_address: "渋谷区神南1-2-3")

      visit admin_order_path(order)

      expect(page).to have_current_path new_admin_session_path
      expect(page).to have_text "ログインしてください"
      expect(page).to have_no_text "渋谷区神南1-2-3"
    end
  end

  context "注文の一覧を見るとき" do
    it "ログインすると注文の一覧が出て、提供日の新しい順に、提供日・利用者・弁当・個数・合計・ステータスが並ぶ" do
      taro = create(:user, name: "山田 太郎")
      hanako = create(:user, name: "佐藤 花子")
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese")
      hamburg = create(:bento, name: "デミグラスハンバーグ弁当", bento_type: "western")
      create(:order, user: taro, quantity: 1, total_price: 734, status: "received",
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 1), bento: hamburg))
      create(:order, user: hanako, quantity: 2, total_price: 1_296,
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3), bento: salmon))
      create(:order, user: taro, quantity: 1, total_price: 648, status: "canceled",
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 2), bento: salmon))
      log_in_as_admin

      expect(page).to have_css "h1", exact_text: "注文"
      expect(page).to have_text(/2026年12月3日（木）.*2026年12月2日（水）.*2026年12月1日（火）/m)
      # 弁当名は、セルの幅いっぱいのリンクなので、前後で改行して読まれる
      expect(page).to have_css "tbody tr", text: "2026年12月3日（木） 佐藤 花子\n鮭の塩焼き弁当\n2 ¥1,296 注文済"
      expect(page).to have_css "tbody tr", text: "2026年12月2日（水） 山田 太郎\n鮭の塩焼き弁当\n1 ¥648 キャンセル済"
      expect(page).to have_css "tbody tr", text: "2026年12月1日（火） 山田 太郎\nデミグラスハンバーグ弁当\n1 ¥734 受取済"
    end

    it "サイドバーの「注文」を押すと、注文の一覧が出る" do
      create(:order, user: create(:user, name: "山田 太郎"))
      log_in_as_admin
      click_link "弁当", exact: true
      expect(page).to have_css "h1", exact_text: "弁当"
      click_link "注文", exact: true

      expect(page).to have_css "h1", exact_text: "注文"
      expect(page).to have_text "山田 太郎"
    end

    it "同じ提供日の注文は、あとから注文したほうが上に出る" do
      daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3))
      create(:order, daily_menu: daily_menu, user: create(:user, name: "先に注文した人"))
      create(:order, daily_menu: daily_menu, user: create(:user, name: "あとから注文した人"))
      log_in_as_admin

      expect(page).to have_css "h1", exact_text: "注文"
      expect(page).to have_text(/あとから注文した人.*先に注文した人/m)
    end

    it "定期注文由来の注文には「定期」と出て、手動注文には出ない" do
      daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3))
      create(:order, daily_menu: daily_menu, user: create(:user, name: "山田 太郎"),
                     subscription: create(:subscription))
      create(:order, daily_menu: daily_menu, user: create(:user, name: "佐藤 花子"))
      log_in_as_admin

      expect(page).to have_css "tbody tr", text: "山田 太郎\n鮭の塩焼き弁当\n定期"
      expect(page).to have_css "tbody tr", text: "佐藤 花子\n鮭の塩焼き弁当"
      expect(page).to have_no_css "tbody tr", text: "佐藤 花子\n鮭の塩焼き弁当\n定期"
    end

    it "提供日を選んで「絞り込む」を押すと、その提供日の注文だけになり、「絞り込みを解除」で全部に戻る" do
      create(:order, user: create(:user, name: "山田 太郎"),
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))
      create(:order, user: create(:user, name: "佐藤 花子"),
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 4)))
      log_in_as_admin
      expect(page).to have_text "佐藤 花子"
      expect(page).to have_no_link "絞り込みを解除"
      fill_in "提供日", with: Date.new(2026, 12, 3)
      click_button "絞り込む"

      expect(page).to have_link "絞り込みを解除"
      expect(page).to have_field "提供日", with: "2026-12-03"
      expect(page).to have_text "山田 太郎"
      expect(page).to have_no_text "佐藤 花子"

      click_link "絞り込みを解除", exact: true

      expect(page).to have_no_link "絞り込みを解除"
      expect(page).to have_field "提供日", with: ""
      expect(page).to have_text "佐藤 花子"
    end

    it "提供日が読めない値（2026-02-30）のときは、絞り込まずに全部を出す" do
      create(:order, user: create(:user, name: "山田 太郎"),
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))
      log_in_as_admin
      visit admin_orders_path(served_on: "2026-02-30")

      expect(page).to have_text "山田 太郎"
      expect(page).to have_field "提供日", with: ""
      expect(page).to have_no_link "絞り込みを解除"
    end

    it "提供日のうしろに余分な文字が付いた値（2026-12-04abc）のときも、絞り込まずに全部を出す" do
      create(:order, user: create(:user, name: "山田 太郎"),
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))
      log_in_as_admin
      visit admin_orders_path(served_on: "2026-12-04abc")

      # 12/4 で絞り込まれていれば、12/3 の注文は出ない
      expect(page).to have_text "山田 太郎"
      expect(page).to have_no_link "絞り込みを解除"
    end

    it "注文が1件も無いと「注文はまだありません」と出る" do
      log_in_as_admin

      expect(page).to have_css "h1", exact_text: "注文"
      expect(page).to have_text "注文はまだありません"
    end

    it "絞り込んだ提供日に注文が無いと「この提供日の注文はありません」と出る" do
      create(:order, user: create(:user, name: "山田 太郎"),
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))
      log_in_as_admin
      visit admin_orders_path(served_on: "2026-12-04")

      expect(page).to have_text "この提供日の注文はありません"
      expect(page).to have_no_text "山田 太郎"
      expect(page).to have_link "絞り込みを解除"
    end

    it "21件あると、1ページ目に20件が出て、「次へ」で残りの1件が出る。絞り込みは残る" do
      daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3))
      # あとから注文した順に並ぶので、21 番が先頭、01 番が最後
      (1..21).each do |number|
        create(:order, daily_menu: daily_menu, user: create(:user, name: format("利用者%02d", number)))
      end
      create(:order, user: create(:user, name: "別の日の人"),
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 4)))
      log_in_as_admin
      visit admin_orders_path(served_on: "2026-12-03")
      expect(page).to have_text "1 / 2 ページ"
      expect(page).to have_no_text "利用者01"
      click_link "次へ ›", exact: true

      expect(page).to have_text "2 / 2 ページ"
      expect(page).to have_text "利用者01"
      expect(page).to have_no_text "利用者02"
      expect(page).to have_no_text "別の日の人"
      expect(page).to have_field "提供日", with: "2026-12-03"
    end

    it "20件ちょうどのときは、ページ送りが出ない" do
      daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3))
      (1..20).each do |number|
        create(:order, daily_menu: daily_menu, user: create(:user, name: format("利用者%02d", number)))
      end
      log_in_as_admin

      expect(page).to have_text "利用者01"
      expect(page).to have_no_text "ページ"
    end
  end

  context "注文の詳細を見るとき" do
    it "一覧の弁当名を押すと、利用者・種類・弁当・提供日・個数・配達先が出て、一覧へ戻れる" do
      daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3),
                                       bento: create(:bento, name: "鮭の塩焼き弁当"))
      create(:order, user: create(:user, name: "山田 太郎", phone_number: "09012345678"),
                     daily_menu: daily_menu, quantity: 2, total_price: 1_296,
                     delivery_address: "渋谷区神南1-2-3 ○○ビル 5F",
                     delivery_area: create(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500041"))
      log_in_as_admin
      click_link "鮭の塩焼き弁当", exact: true

      expect(page).to have_css "h1", exact_text: "注文の詳細"
      expect(page).to have_css "dl div", text: "利用者\n山田 太郎（09012345678）"
      expect(page).to have_css "dl div", text: "種類\n手動注文"
      expect(page).to have_css "dl div", text: "弁当\n鮭の塩焼き弁当"
      expect(page).to have_css "dl div", text: "提供日\n2026年12月3日（木）"
      expect(page).to have_css "dl div", text: "個数\n2個"
      expect(page).to have_css "dl div", text: "配達エリア\n渋谷区神南一丁目（150-0041）"
      expect(page).to have_css "dl div", text: "配達先住所\n渋谷区神南1-2-3 ○○ビル 5F"

      click_link "‹ 注文の一覧へ", exact: true

      expect(page).to have_css "h1", exact_text: "注文"
    end

    it "手動注文（600円・2個）は、ステータスと、単価・割引額 ¥0・小計・消費税・合計が出る" do
      order = create(:order, quantity: 2, unit_price: 600, unit_discount: 0, total_price: 1_296)
      log_in_as_admin
      visit admin_order_path(order)

      expect(page).to have_css "dl div", text: "ステータス\n注文済"
      expect(page).to have_css "dl div", text: "単価（税抜）\n¥600"
      expect(page).to have_css "dl div", text: "割引額（1個あたり）\n¥0"
      expect(page).to have_css "dl div", text: "小計\n¥1,200"
      expect(page).to have_css "dl div", text: "消費税\n¥96"
      expect(page).to have_css "dl div", text: "合計（税込）\n¥1,296"
    end

    it "定期注文由来の注文は、種類が「定期注文」で、割引額が「−¥50」と出る" do
      # 小計 1,100円（（600円 − 50円）× 2個）＋ 消費税 88円
      order = create(:order, subscription: create(:subscription), quantity: 2,
                             unit_price: 600, unit_discount: 50, total_price: 1_188)
      log_in_as_admin
      visit admin_order_path(order)

      expect(page).to have_css "dl div", text: "種類\n定期注文"
      expect(page).to have_css "dl div", text: "割引額（1個あたり）\n−¥50"
      expect(page).to have_css "dl div", text: "小計\n¥1,100"
      expect(page).to have_css "dl div", text: "消費税\n¥88"
      expect(page).to have_css "dl div", text: "合計（税込）\n¥1,188"
    end

    it "配達エリアが無効になり、弁当が非販売になっても、注文に控えた内容のまま出る" do
      daily_menu = create(:daily_menu, bento: create(:bento, name: "鮭の塩焼き弁当", for_sale: false))
      order = create(:order, daily_menu: daily_menu,
                             delivery_area: create(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500041",
                                                                   active: false))
      log_in_as_admin
      visit admin_order_path(order)

      expect(page).to have_css "dl div", text: "弁当\n鮭の塩焼き弁当"
      expect(page).to have_css "dl div", text: "配達エリア\n渋谷区神南一丁目（150-0041）"
    end
  end

  context "ステータスを変えるとき" do
    # 提供日（12/3）の締切を過ぎた時刻。管理者は、締切のあとでも変えられる
    before { travel_to Time.zone.local(2026, 12, 3, 13, 0, 0) }

    it "「受取済」を選んで「変更する」を押し、確認ダイアログで OK を押すと、受取済に変わる" do
      order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))
      log_in_as_admin
      visit admin_order_path(order)
      expect(page).to have_select "ステータス", selected: "注文済", options: %w[注文済 受取済 キャンセル済]
      select "受取済", from: "ステータス"
      accept_confirm("ステータスを変更します。よろしいですか？") { click_button "変更する" }

      expect(page).to have_text "ステータスを変更しました"
      expect(page).to have_css "h1", exact_text: "注文の詳細"
      expect(page).to have_css "dl div", text: "ステータス\n受取済"
      expect(page).to have_select "ステータス", selected: "受取済"
      expect(order.reload.status).to eq "received"
    end

    it "確認ダイアログでキャンセルを押すと、ステータスは変わらない" do
      order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))
      log_in_as_admin
      visit admin_order_path(order)
      select "キャンセル済", from: "ステータス"
      dismiss_confirm("ステータスを変更します。よろしいですか？") { click_button "変更する" }

      expect(page).to have_css "dl div", text: "ステータス\n注文済"
      expect(page).to have_no_text "ステータスを変更しました"
      expect(order.reload.status).to eq "ordered"
    end

    it "締切のあとにキャンセル済へ変えると、その注文は利用者の請求金額から外れる" do
      user = create(:user, name: "山田 太郎")
      order = create(:order, user: user, total_price: 1_296,
                             daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))
      log_in_as_admin
      visit admin_user_path(user)
      expect(page).to have_text "2026年12月の請求金額：¥1,296"
      visit admin_order_path(order)
      select "キャンセル済", from: "ステータス"
      accept_confirm { click_button "変更する" }
      expect(page).to have_text "ステータスを変更しました"
      visit admin_user_path(user)

      expect(page).to have_text "2026年12月の請求金額：¥0"
    end

    it "残数が足りない手動注文は、キャンセル済から戻せず、理由が出て、キャンセル済のまま" do
      daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), capacity: 3)
      create(:order, daily_menu: daily_menu, quantity: 2)
      order = create(:order, daily_menu: daily_menu, quantity: 2, total_price: 1_296, status: "canceled")
      log_in_as_admin
      visit admin_order_path(order)
      select "注文済", from: "ステータス"
      accept_confirm { click_button "変更する" }

      expect(page).to have_text "残数が足りないため、キャンセル済から戻せません（残り1個、この注文は2個）。" \
                                "日別献立の提供数上限を増やしてから、変更してください"
      expect(page).to have_css "dl div", text: "ステータス\nキャンセル済"
      expect(page).to have_select "ステータス", selected: "キャンセル済"
      expect(order.reload.status).to eq "canceled"
    end

    it "同じ提供日の合計が3個を超える注文は、キャンセル済から戻せず、理由が出る" do
      user = create(:user)
      other_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3),
                                       bento: create(:bento, name: "デミグラスハンバーグ弁当", bento_type: "western"))
      create(:order, user: user, daily_menu: other_menu, quantity: 2)
      order = create(:order, user: user, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)),
                             quantity: 2, total_price: 1_296, status: "canceled")
      log_in_as_admin
      visit admin_order_path(order)
      select "受取済", from: "ステータス"
      accept_confirm { click_button "変更する" }

      expect(page).to have_text "この利用者の同じ提供日の注文が、合計3個を超えるため、キャンセル済から戻せません" \
                                "（ほかの注文の合計2個、この注文は2個）"
      expect(page).to have_css "dl div", text: "ステータス\nキャンセル済"
      expect(order.reload.status).to eq "canceled"
    end
  end
end

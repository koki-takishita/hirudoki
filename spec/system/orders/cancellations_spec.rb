require "rails_helper"

RSpec.describe "注文のキャンセル" do
  describe "2026/12/03（木）9:00 に、12/3 の「鮭の塩焼き弁当」（600円）を 2個注文してあるとき" do
    before do
      travel_to Time.zone.local(2026, 12, 3, 9, 0, 0)
      user = log_in_as_user
      bento = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese", price: 600)
      daily_menu = create(:daily_menu, bento: bento, served_on: Date.new(2026, 12, 3), capacity: 10)
      # 合計金額は、小計 1,200円（600円 × 2個）＋ 消費税 96円
      create(:order, user: user, daily_menu: daily_menu, quantity: 2, unit_price: 600, unit_discount: 0,
                     total_price: 1_296)
    end

    # before で作った、ログインした利用者の注文
    def own_order
      User.find_by!(email: "taro@example.com").orders.sole
    end

    it "締切の前の注文詳細には、受付期限と、「個数を変更する」「注文をキャンセルする」が出る" do
      visit order_path(own_order)

      expect(page).to have_css "h1", text: "注文詳細"
      expect(page).to have_text "2026年12月3日（木）10:00 までは、個数の変更・キャンセルができます"
      expect(page).to have_link "個数を変更する", exact: true
      expect(page).to have_button "注文をキャンセルする", exact: true
      expect(page).to have_text "キャンセルした注文は、元に戻せません"
    end

    it "「注文をキャンセルする」を押し、確認ダイアログで OK すると、キャンセル済になり、ボタンが消える" do
      visit order_path(own_order)
      accept_confirm("この注文をキャンセルします。よろしいですか？") { click_button "注文をキャンセルする" }

      expect(page).to have_text "注文をキャンセルしました"
      expect(page).to have_current_path order_path(own_order)
      expect(page).to have_text "ステータス\nキャンセル済"
      expect(page).to have_no_button "注文をキャンセルする", disabled: :all
      expect(page).to have_no_link "個数を変更する"
      expect(page).to have_no_text "個数の変更・キャンセルができます"
      # キャンセルしても、合計金額は書き換えない
      expect(page).to have_text "合計（税込）\n¥1,296"
      expect(own_order).to have_attributes(status: "canceled", total_price: 1_296)
    end

    it "確認ダイアログでキャンセルを選ぶと、注文済のまま変わらない" do
      visit order_path(own_order)
      dismiss_confirm("この注文をキャンセルします。よろしいですか？") { click_button "注文をキャンセルする" }

      expect(page).to have_text "ステータス\n注文済"
      expect(page).to have_no_text "注文をキャンセルしました"
      expect(page).to have_button "注文をキャンセルする"
      expect(own_order.status).to eq "ordered"
    end

    it "キャンセルすると、献立の残りが戻る（上限 10 の献立が、残り 8 個 → 残り 10 個）" do
      visit daily_menu_path(DailyMenu.sole)

      expect(page).to have_text "受付中（残り 8 個）"

      visit order_path(own_order)
      accept_confirm { click_button "注文をキャンセルする" }
      expect(page).to have_text "注文をキャンセルしました"
      visit daily_menu_path(DailyMenu.sole)

      expect(page).to have_text "受付中（残り 10 個）"
    end

    it "締切（10:00:01）を過ぎた注文の詳細には、2つのボタンが押せない形で出て、できない理由が出る（10:00:00 ちょうどは、押せる）" do
      travel_to Time.zone.local(2026, 12, 3, 10, 0, 0)
      visit order_path(own_order)

      expect(page).to have_button "注文をキャンセルする", disabled: false
      expect(page).to have_link "個数を変更する"

      travel_to Time.zone.local(2026, 12, 3, 10, 0, 1)
      visit order_path(own_order)

      expect(page).to have_css "h1", text: "注文詳細"
      expect(page).to have_button "個数を変更する", disabled: true
      expect(page).to have_button "注文をキャンセルする", disabled: true
      expect(page).to have_no_link "個数を変更する"
      expect(page).to have_text "受付期限を過ぎたため、個数の変更・キャンセルはできません"
      expect(page).to have_no_text "までは、個数の変更・キャンセルができます"
    end

    it "受取済の注文の詳細には、締切の前でも、ボタンも受付期限の案内も出ない" do
      own_order.update!(status: "received")
      visit order_path(own_order)

      expect(page).to have_text "ステータス\n受取済"
      expect(page).to have_no_button "注文をキャンセルする", disabled: :all
      expect(page).to have_no_button "個数を変更する", disabled: :all
      expect(page).to have_no_link "個数を変更する"
      expect(page).to have_no_text "個数の変更・キャンセル"
    end

    it "注文詳細を 9:59 に開き、10:00:01 に「注文をキャンセルする」を押すと、キャンセルできないと出て、注文済のまま" do
      travel_to Time.zone.local(2026, 12, 3, 9, 59, 0)
      visit order_path(own_order)
      travel_to Time.zone.local(2026, 12, 3, 10, 0, 1)
      accept_confirm { click_button "注文をキャンセルする" }

      expect(page).to have_css "[role='alert']", text: "この注文は、個数の変更・キャンセルができません"
      expect(page).to have_text "ステータス\n注文済"
      expect(page).to have_button "注文をキャンセルする", disabled: true
      expect(own_order.status).to eq "ordered"
    end

    it "注文詳細を開いたあとに、管理者が受取済に変えた注文は、キャンセルできないと出て、受取済のまま" do
      visit order_path(own_order)
      own_order.update!(status: "received")
      accept_confirm { click_button "注文をキャンセルする" }

      expect(page).to have_css "[role='alert']", text: "この注文は、個数の変更・キャンセルができません"
      expect(page).to have_text "ステータス\n受取済"
      expect(own_order.status).to eq "received"
    end
  end

  it "定期注文由来の注文も、キャンセルできる" do
    travel_to Time.zone.local(2026, 12, 3, 9, 0, 0)
    user = log_in_as_user
    order = create(:order, user: user, subscription: create(:subscription, user: user),
                           daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)),
                           quantity: 2, unit_price: 600, unit_discount: 50, total_price: 1_188)
    visit order_path(order)
    accept_confirm { click_button "注文をキャンセルする" }

    expect(page).to have_text "注文をキャンセルしました"
    expect(page).to have_text "ステータス\nキャンセル済 定期"
    expect(order.reload.status).to eq "canceled"
  end
end

require "rails_helper"

RSpec.describe "注文の個数の変更" do
  describe "2026/12/03（木）9:00 に、12/3 の「鮭の塩焼き弁当」（600円・提供数上限 10）を 2個注文してあるとき" do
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

    it "注文詳細の「個数を変更する」を押すと、個数の変更の画面に移り、いまの個数（2個）が選ばれている" do
      visit order_path(own_order)
      click_link "個数を変更する", exact: true

      expect(page).to have_css "h1", text: "個数の変更"
      expect(page).to have_current_path edit_order_path(own_order)
      expect(page).to have_text "鮭の塩焼き弁当"
      expect(page).to have_text "2026年12月3日（木）"
      expect(page).to have_checked_field "2個", visible: :all
      expect(find("dt", text: "小計").sibling("dd")).to have_text "¥1,200", exact: true
      expect(find("dt", text: "合計（税込）").sibling("dd")).to have_text "¥1,296", exact: true
      expect(page).to have_text "金額は、注文したときの単価で計算しています。"
      expect(page).to have_text "2026年12月3日（木）10:00 までは、何度でも変更できます。"
    end

    it "個数を選び直すと、小計と合計（税込）が、選んだ個数の金額に切り替わる" do
      visit edit_order_path(own_order)
      choose "3個"

      # 600円 × 3個 ＝ 1,800円。消費税 144円を足して 1,944円
      expect(find("dt", text: "小計").sibling("dd")).to have_text "¥1,800", exact: true
      expect(find("dt", text: "合計（税込）").sibling("dd")).to have_text "¥1,944", exact: true
    end

    it "3個を選んで「個数を変更する」を押し、確認ダイアログで OK すると、注文詳細に移り、変更後の個数と合計が出る" do
      visit edit_order_path(own_order)
      choose "3個"
      accept_confirm("個数を変更します。よろしいですか？") { click_button "個数を変更する" }

      expect(page).to have_css "h1", text: "注文詳細"
      expect(page).to have_text "個数を変更しました"
      expect(page).to have_current_path order_path(own_order)
      expect(page).to have_text "個数\n3個"
      # 小計は 600円 × 3個。消費税は 1,800円の 8%
      expect(page).to have_text "小計\n¥1,800\n消費税\n¥144\n合計（税込）\n¥1,944"
      expect(own_order).to have_attributes(quantity: 3, total_price: 1_944)
    end

    it "確認ダイアログでキャンセルを選ぶと、個数の変更の画面のままで、個数は変わらない" do
      visit edit_order_path(own_order)
      choose "3個"
      dismiss_confirm("個数を変更します。よろしいですか？") { click_button "個数を変更する" }

      expect(page).to have_css "h1", text: "個数の変更"
      expect(page).to have_no_text "個数を変更しました"
      expect(own_order).to have_attributes(quantity: 2, total_price: 1_296)
    end

    it "注文のあとに弁当の価格を 700円に変えても、個数の変更の画面の金額は、注文したときの 600円で計算している" do
      Bento.sole.update!(price: 700)
      visit edit_order_path(own_order)
      choose "3個"

      # 700円で計算すると、小計 2,100円・合計 2,268円になる
      expect(find("dt", text: "小計").sibling("dd")).to have_text "¥1,800", exact: true
      expect(find("dt", text: "合計（税込）").sibling("dd")).to have_text "¥1,944", exact: true
    end

    it "残りが足りない個数に変えようとすると、理由が個数の下に出て、選んだ個数（3個）は残り、個数は変わらない" do
      # 上限 10 − ほかの利用者の注文 8個（3個 ＋ 3個 ＋ 2個）＝ この注文の 2個を戻した残数は 2
      create_list(:order, 2, daily_menu: DailyMenu.sole, quantity: 3)
      create(:order, daily_menu: DailyMenu.sole, quantity: 2)
      visit edit_order_path(own_order)
      choose "3個"
      accept_confirm { click_button "個数を変更する" }

      expect(page).to have_text "入力内容を確認してください（1件）"
      within "fieldset", text: "変更後の個数" do
        expect(page).to have_text "残りが足りないため、3個には変更できません。2個までにしてください"
      end
      expect(page).to have_css "h1", text: "個数の変更"
      expect(page).to have_checked_field "3個", visible: :all
      expect(own_order).to have_attributes(quantity: 2, total_price: 1_296)
    end

    it "同じ提供日に別の注文 1個があると、3個には変えられず、2個までと出る" do
      # 別の注文を足す前に取っておく（own_order は、注文が1件のときだけ使える）
      order = own_order
      western_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3),
                                         bento: create(:bento, name: "デミグラスハンバーグ弁当", bento_type: "western"))
      create(:order, user: order.user, daily_menu: western_menu, quantity: 1)
      visit edit_order_path(order)
      choose "3個"
      accept_confirm { click_button "個数を変更する" }

      within "fieldset", text: "変更後の個数" do
        expect(page).to have_text "同じ提供日の注文は、合わせて3個までです。ほかの注文が1個あるため、2個までにしてください"
      end
      expect(order.reload.quantity).to eq 2
    end

    it "個数の変更の画面を 9:59 に開き、10:00:01 に保存すると、注文詳細に移り、変更できないと出て、個数は変わらない" do
      travel_to Time.zone.local(2026, 12, 3, 9, 59, 0)
      visit edit_order_path(own_order)
      choose "3個"
      travel_to Time.zone.local(2026, 12, 3, 10, 0, 1)
      accept_confirm { click_button "個数を変更する" }

      expect(page).to have_css "h1", text: "注文詳細"
      expect(page).to have_current_path order_path(own_order)
      expect(page).to have_css "[role='alert']", text: "この注文は、個数の変更・キャンセルができません"
      expect(page).to have_text "個数\n2個"
      expect(own_order).to have_attributes(quantity: 2, total_price: 1_296)
    end

    it "個数の変更の画面を開いたあとに、管理者が受取済に変えた注文は、保存すると、注文詳細に移り、変更できないと出る" do
      visit edit_order_path(own_order)
      choose "3個"
      own_order.update!(status: "received")
      accept_confirm { click_button "個数を変更する" }

      expect(page).to have_css "h1", text: "注文詳細"
      expect(page).to have_css "[role='alert']", text: "この注文は、個数の変更・キャンセルができません"
      expect(own_order).to have_attributes(quantity: 2, status: "received")
    end

    it "10:00:00 ちょうどに保存すると、変えられる" do
      visit edit_order_path(own_order)
      choose "1個"
      travel_to Time.zone.local(2026, 12, 3, 10, 0, 0)
      accept_confirm { click_button "個数を変更する" }

      expect(page).to have_text "個数を変更しました"
      expect(page).to have_text "個数\n1個"
      expect(own_order).to have_attributes(quantity: 1, total_price: 648)
    end

    it "「‹ 注文詳細へ」を押すと、注文詳細に戻る" do
      visit edit_order_path(own_order)
      click_link "‹ 注文詳細へ", exact: true

      expect(page).to have_css "h1", text: "注文詳細"
      expect(page).to have_current_path order_path(own_order)
    end

    it "締切を過ぎた注文の個数の変更の URL を開くと、注文詳細に移り、変更できないと出る" do
      travel_to Time.zone.local(2026, 12, 3, 10, 0, 1)
      visit edit_order_path(own_order)

      expect(page).to have_css "h1", text: "注文詳細"
      expect(page).to have_current_path order_path(own_order)
      expect(page).to have_css "[role='alert']", text: "この注文は、個数の変更・キャンセルができません"
    end

    it "受取済の注文の個数の変更の URL を開くと、注文詳細に移り、変更できないと出る" do
      own_order.update!(status: "received")
      visit edit_order_path(own_order)

      expect(page).to have_css "h1", text: "注文詳細"
      expect(page).to have_current_path order_path(own_order)
      expect(page).to have_css "[role='alert']", text: "この注文は、個数の変更・キャンセルができません"
    end

    # テスト環境は、404 の画面の代わりに例外の詳しい画面を出す（404 の画面そのものは error_pages_spec で確かめる）
    it "ほかの利用者の注文の個数の変更の URL は、404 になる（自分の注文は開ける）" do
      others_order = create(:order, user: create(:user, email: "hanako@example.com"), daily_menu: DailyMenu.sole)
      visit edit_order_path(others_order)

      expect(page).to have_text "ActiveRecord::RecordNotFound"
      expect(page).to have_no_css "h1", text: "個数の変更"

      visit edit_order_path(own_order)

      expect(page).to have_css "h1", text: "個数の変更"
    end
  end

  it "定期注文由来の注文（割引単価 50円）も、個数を変えられる。金額は、割引単価 50円のまま計算する" do
    travel_to Time.zone.local(2026, 12, 3, 9, 0, 0)
    user = log_in_as_user
    # 合計金額は、小計 1,100円（（600円 − 50円）× 2個）＋ 消費税 88円
    order = create(:order, user: user, subscription: create(:subscription, user: user),
                           daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)),
                           quantity: 2, unit_price: 600, unit_discount: 50, total_price: 1_188)
    visit order_path(order)
    click_link "個数を変更する", exact: true
    choose "3個"
    accept_confirm { click_button "個数を変更する" }

    expect(page).to have_text "個数を変更しました"
    expect(page).to have_text "個数\n3個"
    # 小計 1,650円（（600円 − 50円）× 3個）＋ 消費税 132円
    expect(page).to have_text "割引額（1個あたり）\n−¥50\n小計\n¥1,650\n消費税\n¥132\n合計（税込）\n¥1,782"
  end

  it "ログインせずに個数の変更の URL を開くと、ログインの画面に移る" do
    order = create(:order)
    visit edit_order_path(order)

    expect(page).to have_css "h1", text: "ログイン"
    expect(page).to have_current_path new_session_path
    expect(page).to have_text "ログインしてください"
  end
end

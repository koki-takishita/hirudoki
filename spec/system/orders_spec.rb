require "rails_helper"

RSpec.describe "注文詳細" do
  describe "手動注文（600円の鮭の塩焼き弁当を2個）" do
    before do
      user = log_in_as_user
      bento = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese", price: 600)
      daily_menu = create(:daily_menu, bento: bento, served_on: Date.new(2026, 12, 3))
      delivery_area = create(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500041")
      # 合計金額は、小計 1,200円（600円 × 2個）＋ 消費税 96円
      order = create(:order, user: user, daily_menu: daily_menu, delivery_area: delivery_area, quantity: 2,
                             delivery_address: "渋谷区神南1-2-3 ○○ビル 5F", unit_price: 600, unit_discount: 0,
                             total_price: 1_296)
      visit order_path(order)
    end

    it "ステータス・弁当・提供日・個数・配達先が出て、「定期」は出ない" do
      expect(page).to have_css "h1", text: "注文詳細"
      expect(page).to have_text "ステータス\n注文済"
      # ナビに「定期注文」があるので、画面の文字ではなく「定期」の印で確かめる
      expect(page).to have_no_css ".subscription-badge"
      expect(page).to have_text "弁当\n鮭の塩焼き弁当"
      expect(page).to have_text "弁当タイプ\n和食"
      expect(page).to have_text "提供日\n2026年12月3日（木）"
      expect(page).to have_text "個数\n2個"
      expect(page).to have_text "配達エリア\n渋谷区神南一丁目（150-0041）"
      expect(page).to have_text "配達先住所\n渋谷区神南1-2-3 ○○ビル 5F"
    end

    it "タブバーは「マイページ」だけが現在地になる" do
      expect(page).to have_css "h1", text: "注文詳細"
      expect(page).to have_css "a[aria-current='page']", text: "マイページ"
      expect(page).to have_css "a[aria-current='page']", count: 1
    end

    it "金額の内訳（単価・割引額・小計・消費税・合計）が出る" do
      expect(page).to have_css "h1", text: "注文詳細"
      expect(page).to have_text "単価（税抜）\n¥600"
      expect(page).to have_text "割引額（1個あたり）\n¥0"
      expect(page).to have_text "小計\n¥1,200"
      expect(page).to have_text "消費税\n¥96"
      expect(page).to have_text "合計（税込）\n¥1,296"
    end
  end

  it "定期注文由来の注文は、「定期」と、割引額・割引後の小計が出る" do
    user = log_in_as_user
    subscription = create(:subscription, user: user)
    # 小計 1,100円（（600円 − 50円）× 2個）＋ 消費税 88円
    order = create(:order, user: user, subscription: subscription, quantity: 2, unit_price: 600, unit_discount: 50,
                           total_price: 1_188)
    visit order_path(order)

    expect(page).to have_css "h1", text: "注文詳細"
    expect(page).to have_text "ステータス\n注文済 定期"
    expect(page).to have_text "単価（税抜）\n¥600"
    expect(page).to have_text "割引額（1個あたり）\n−¥50"
    expect(page).to have_text "小計\n¥1,100"
    expect(page).to have_text "消費税\n¥88"
    expect(page).to have_text "合計（税込）\n¥1,188"
  end

  it "受取済・キャンセル済の注文は、ステータスがその名前で出る" do
    user = log_in_as_user
    daily_menu = create(:daily_menu)
    received_order = create(:order, user: user, daily_menu: daily_menu, status: "received")
    canceled_order = create(:order, user: user, daily_menu: daily_menu, status: "canceled")
    visit order_path(received_order)

    expect(page).to have_text "ステータス\n受取済"

    visit order_path(canceled_order)

    expect(page).to have_text "ステータス\nキャンセル済"
  end

  # テスト環境は、404 の画面の代わりに例外の詳しい画面を出す（404 の画面そのものは error_pages_spec で確かめる）
  it "ほかの利用者の注文は開けず、404 になる（自分の注文は開ける）" do
    user = log_in_as_user
    daily_menu = create(:daily_menu)
    own_order = create(:order, user: user, daily_menu: daily_menu, delivery_address: "渋谷区神南1-2-3 ○○ビル 5F")
    others_order = create(:order, user: create(:user, email: "hanako@example.com"), daily_menu: daily_menu,
                                  delivery_address: "新宿区西新宿2-8-1")
    visit order_path(others_order)

    expect(page).to have_text "ActiveRecord::RecordNotFound"
    expect(page).to have_no_text "新宿区西新宿2-8-1"

    visit order_path(own_order)

    expect(page).to have_text "渋谷区神南1-2-3 ○○ビル 5F"
  end

  it "無い ID の注文は、404 になる" do
    log_in_as_user
    visit order_path(0)

    expect(page).to have_text "ActiveRecord::RecordNotFound"
  end

  it "管理者としてだけログインしているときは開けず、利用者のログインの画面に移る" do
    order = create(:order, delivery_address: "渋谷区神南1-2-3 ○○ビル 5F")
    log_in_as_admin
    visit order_path(order)

    expect(page).to have_css "h1", text: "ログイン"
    expect(page).to have_current_path new_session_path
    expect(page).to have_no_text "渋谷区神南1-2-3 ○○ビル 5F"
  end

  describe "ログインしていないとき" do
    it "とても長い URL（クエリが 2,500 文字）で開いても、エラーの画面にせず、ログインの画面に移る" do
      order = create(:order)
      visit order_path(order, x: "a" * 2500)

      expect(page).to have_css "h1", text: "ログイン"
      expect(page).to have_text "ログインしてください"
    end

    it "ログインに1回失敗しても、次に成功すると、開こうとしていた注文詳細に戻る" do
      user = create(:user, email: "taro@example.com", password: "user-password1")
      order = create(:order, user: user)
      visit order_path(order)
      fill_in "メールアドレス", with: "taro@example.com"
      fill_in "パスワード", with: "wrong-password1"
      click_button "ログインする"

      expect(page).to have_text "メールアドレスかパスワードが違います"

      fill_in "パスワード", with: "user-password1"
      click_button "ログインする"

      expect(page).to have_current_path order_path(order)
    end

    it "ログインが切れたあとに「ログアウト」を押しても、その送信は戻る先に覚えず、ログインすると献立の画面に移る" do
      log_in_as_user
      # ログインの状態（セッションの Cookie）だけを消す。画面には「ログアウト」のボタンが残っている
      page.driver.browser.manage.delete_all_cookies
      click_button "ログアウト"

      expect(page).to have_css "h1", text: "ログイン"

      fill_in "メールアドレス", with: "taro@example.com"
      fill_in "パスワード", with: "user-password1"
      click_button "ログインする"

      expect(page).to have_current_path root_path
    end

    it "注文詳細は開けず、ログインの画面に移る" do
      order = create(:order, delivery_address: "渋谷区神南1-2-3 ○○ビル 5F")
      visit order_path(order)

      expect(page).to have_css "h1", text: "ログイン"
      expect(page).to have_current_path new_session_path
      expect(page).to have_text "ログインしてください"
      expect(page).to have_no_text "渋谷区神南1-2-3 ○○ビル 5F"
    end

    it "ログインすると、献立の画面ではなく、開こうとしていた注文詳細に戻る" do
      user = create(:user, email: "taro@example.com", password: "user-password1")
      order = create(:order, user: user, delivery_address: "渋谷区神南1-2-3 ○○ビル 5F")
      visit order_path(order)

      expect(page).to have_css "h1", text: "ログイン"

      fill_in "メールアドレス", with: "taro@example.com"
      fill_in "パスワード", with: "user-password1"
      click_button "ログインする"

      expect(page).to have_text "ログインしました"
      expect(page).to have_css "h1", text: "注文詳細"
      expect(page).to have_current_path order_path(order)
      expect(page).to have_text "渋谷区神南1-2-3 ○○ビル 5F"
    end

    it "戻る先を覚えたままにせず、ログアウトして入り直すと献立の画面に移る" do
      user = create(:user, email: "taro@example.com", password: "user-password1")
      visit order_path(create(:order, user: user))
      fill_in "メールアドレス", with: "taro@example.com"
      fill_in "パスワード", with: "user-password1"
      click_button "ログインする"

      expect(page).to have_css "h1", text: "注文詳細"

      click_button "ログアウト"

      expect(page).to have_text "ログアウトしました"

      fill_in "メールアドレス", with: "taro@example.com"
      fill_in "パスワード", with: "user-password1"
      click_button "ログインする"

      expect(page).to have_css "h1", text: "献立"
      expect(page).to have_current_path root_path
    end
  end
end

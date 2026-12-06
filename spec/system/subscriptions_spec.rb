require "rails_helper"

RSpec.describe "定期注文設定" do
  context "ログインしていないとき" do
    it "定期注文設定の一覧を開けず、ログインの画面に移る" do
      visit subscriptions_path

      expect(page).to have_current_path new_session_path
      expect(page).to have_text "ログインしてください"
    end

    it "定期注文設定の登録の画面を開けず、ログインの画面に移る" do
      visit new_subscription_path(day_of_week: 1)

      expect(page).to have_current_path new_session_path
      expect(page).to have_text "ログインしてください"
    end

    it "定期注文設定の編集の画面を開けず、ログインの画面に移る" do
      subscription = create(:subscription)
      visit edit_subscription_path(subscription)

      expect(page).to have_current_path new_session_path
      expect(page).to have_text "ログインしてください"
    end

    it "タブバーは出ない" do
      visit root_path

      expect(page).to have_css "h1", text: "献立"
      expect(page).to have_no_link "定期注文"
    end
  end

  context "ログインしているとき" do
    it "タブバーの「定期注文」を押すと、月〜金の5行が「設定なし」で並ぶ" do
      log_in_as_user
      click_link "定期注文", exact: true

      expect(page).to have_css "h1", text: "定期注文"
      expect(page).to have_css "a[aria-current='page']", text: "定期注文"
      expect(page).to have_css "a[aria-current='page']", count: 1
      expect(page).to have_text(/月.*設定なし.*火.*設定なし.*水.*設定なし.*木.*設定なし.*金.*設定なし/m)
      expect(page).to have_link "月曜日の定期注文を設定する"
      expect(page).to have_no_link "土曜日の定期注文を設定する"
      expect(page).to have_no_link "日曜日の定期注文を設定する"
    end

    it "月曜の行から登録すると、一覧の月曜の行に内容と「利用中」が出る" do
      create(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500041")
      log_in_as_user
      visit subscriptions_path
      click_link "月曜日の定期注文を設定する", exact: true
      choose "ヘルシー"
      choose "2個"
      select "渋谷区神南一丁目（150-0041）", from: "配達エリア"
      fill_in "配達先住所", with: "渋谷区神南1-2-3 ○○ビル 5F"
      accept_confirm("この内容で保存します。よろしいですか？") { click_button "この内容で保存する" }

      expect(page).to have_css "[role='status']", exact_text: "定期注文を保存しました"
      within "li", text: "月" do
        expect(page).to have_text "ヘルシー 2個"
        expect(page).to have_text "利用中"
        expect(page).to have_text "渋谷区神南一丁目・渋谷区神南1-2-3 ○○ビル 5F"
      end
    end

    it "設定が2件あると、それぞれの曜日の行に内容が出て、「設定する」はほかの曜日の行にだけ残る" do
      delivery_area = create(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500041")
      log_in_as_user
      user = User.find_by!(email: "taro@example.com")
      create(:subscription, user: user, day_of_week: 1, bento_type: "healthy", quantity: 2,
                            delivery_area: delivery_area)
      create(:subscription, user: user, day_of_week: 3, bento_type: "japanese", quantity: 1, active: false,
                            delivery_area: delivery_area)
      visit subscriptions_path

      within("li", text: "月") { expect(page).to have_text(/ヘルシー 2個 利用中\s+渋谷区神南一丁目・/) }
      within("li", text: "水") { expect(page).to have_text(/和食 1個 停止中\s+渋谷区神南一丁目・/) }
      expect(page).to have_no_link "月曜日の定期注文を設定する"
      expect(page).to have_link "火曜日の定期注文を設定する"
    end

    it "何も選ばずに保存すると、項目ごとに理由が出て、登録されない" do
      create(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500041")
      log_in_as_user
      visit new_subscription_path(day_of_week: 1)
      expect(page).to have_css "h1", text: "月曜日の定期注文"
      accept_confirm { click_button "この内容で保存する" }

      expect(page).to have_text "入力内容を確認してください（4件）"
      expect(page).to have_text "弁当タイプを選択してください"
      expect(page).to have_text "個数を選択してください"
      expect(page).to have_text "配達エリアを選択してください"
      expect(page).to have_text "配達先住所を入力してください"
      expect(Subscription.count).to eq 0
    end

    it "入力エラーのとき、入力した値が残る" do
      create(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500041")
      log_in_as_user
      visit new_subscription_path(day_of_week: 3)
      expect(page).to have_css "h1", text: "水曜日の定期注文"
      choose "中華"
      choose "3個"
      select "渋谷区神南一丁目（150-0041）", from: "配達エリア"
      accept_confirm { click_button "この内容で保存する" }

      expect(page).to have_text "入力内容を確認してください（1件）"
      expect(page).to have_css "h1", text: "水曜日の定期注文"
      # ラジオボタンは CSS で見えなくして、ラベルをボタンの形にしているので、見えない要素も探す
      expect(page).to have_checked_field "中華", visible: :all
      expect(page).to have_checked_field "3個", visible: :all
      expect(page).to have_select "配達エリア", selected: "渋谷区神南一丁目（150-0041）"
    end

    it "「停止する」を選ぶと、注意書きが停止するときの分に切り替わる" do
      log_in_as_user
      visit new_subscription_path(day_of_week: 1)

      expect(page).to have_checked_field "利用する", visible: :all
      expect(page).to have_text "「利用する」で保存すると"
      expect(page).to have_no_text "「停止する」で保存すると"

      choose "停止する"

      expect(page).to have_text "「停止する」で保存すると"
      expect(page).to have_no_text "「利用する」で保存すると"
    end

    it "「停止する」で登録すると、一覧に「停止中」と、入った注文が残る案内が出る" do
      create(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500041")
      log_in_as_user
      visit new_subscription_path(day_of_week: 5)
      expect(page).to have_css "h1", text: "金曜日の定期注文"
      choose "停止する"
      choose "和食"
      choose "1個"
      select "渋谷区神南一丁目（150-0041）", from: "配達エリア"
      fill_in "配達先住所", with: "渋谷区神南1-2-3"
      accept_confirm { click_button "この内容で保存する" }

      expect(page).to have_css "[role='status']",
                               exact_text: "定期注文を停止しました。すでに入った注文は、そのまま届きます。" \
                                           "不要な場合は、提供日当日の 10:00 までにマイページからキャンセルしてください"
      within "li", text: "金" do
        expect(page).to have_text "和食 1個"
        expect(page).to have_text "停止中"
      end
    end

    it "配達エリアの選択肢には、有効な配達エリアだけが郵便番号の小さい順に出る" do
      create(:delivery_area, name: "渋谷区道玄坂二丁目", postal_code: "1500043")
      create(:delivery_area, name: "渋谷区宇田川町", postal_code: "1500042", active: false)
      create(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500041")
      log_in_as_user
      visit new_subscription_path(day_of_week: 1)

      expect(page).to have_select "配達エリア",
                                  options: ["選択してください", "渋谷区神南一丁目（150-0041）", "渋谷区道玄坂二丁目（150-0043）"]
    end

    it "すでに設定がある曜日の登録の画面を開くと、編集の画面に移る" do
      log_in_as_user
      subscription = create(:subscription, user: User.find_by!(email: "taro@example.com"), day_of_week: 1,
                                           delivery_address: "渋谷区神南1-2-3")
      visit new_subscription_path(day_of_week: 1)

      expect(page).to have_css "h1", text: "月曜日の定期注文"
      expect(page).to have_current_path edit_subscription_path(subscription)
      expect(page).to have_field "配達先住所", with: "渋谷区神南1-2-3"
    end

    it "登録の画面を開いたあとに、同じ曜日の設定ができていると、理由が出て登録されない" do
      delivery_area = create(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500041")
      log_in_as_user
      visit new_subscription_path(day_of_week: 1)
      expect(page).to have_css "h1", text: "月曜日の定期注文"
      create(:subscription, user: User.find_by!(email: "taro@example.com"), day_of_week: 1,
                            delivery_area: delivery_area)
      choose "洋食"
      choose "1個"
      select "渋谷区神南一丁目（150-0041）", from: "配達エリア"
      fill_in "配達先住所", with: "渋谷区神南1-2-3"
      accept_confirm { click_button "この内容で保存する" }

      expect(page).to have_text "この曜日の定期注文は、すでに設定されています"
      expect(Subscription.count).to eq 1
    end

    it "URL の曜日が土曜（6）だと、一覧に戻って理由が出る" do
      log_in_as_user
      visit new_subscription_path(day_of_week: 6)

      expect(page).to have_css "h1", text: "定期注文"
      expect(page).to have_current_path subscriptions_path
      expect(page).to have_text "曜日は月曜日から金曜日の中から選んでください"
    end

    it "フォームの見えない項目の曜日を土曜（6）に書き換えて保存すると、登録されず、一覧に戻って理由が出る" do
      create(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500041")
      log_in_as_user
      visit new_subscription_path(day_of_week: 1)
      expect(page).to have_css "h1", text: "月曜日の定期注文"
      page.execute_script(%(document.querySelector("input[name='subscription[day_of_week]']").value = "6"))
      choose "和食"
      choose "1個"
      select "渋谷区神南一丁目（150-0041）", from: "配達エリア"
      fill_in "配達先住所", with: "渋谷区神南1-2-3"
      accept_confirm { click_button "この内容で保存する" }

      expect(page).to have_text "曜日は月曜日から金曜日の中から選んでください"
      expect(page).to have_current_path subscriptions_path
      expect(Subscription.count).to eq 0
    end

    it "ほかの利用者の設定は、自分の一覧に出ない" do
      create(:subscription, user: create(:user, email: "hanako@example.com"), day_of_week: 1, bento_type: "healthy",
                            quantity: 2)
      log_in_as_user
      create(:subscription, user: User.find_by!(email: "taro@example.com"), day_of_week: 2, bento_type: "chinese",
                            quantity: 1)
      click_link "定期注文", exact: true

      expect(page).to have_css "h1", text: "定期注文"
      expect(page).to have_text "中華 1個"
      expect(page).to have_no_text "ヘルシー 2個"
      expect(page).to have_link "月曜日の定期注文を設定する"
    end
  end

  context "設定を編集するとき" do
    it "設定がある曜日の行を押すと、編集の画面に保存した内容が入っている" do
      delivery_area = create(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500041")
      log_in_as_user
      create(:subscription, user: User.find_by!(email: "taro@example.com"), day_of_week: 1, bento_type: "healthy",
                            quantity: 2, delivery_area: delivery_area, delivery_address: "渋谷区神南1-2-3 ○○ビル 5F")
      visit subscriptions_path
      within("li", text: "月") { click_link "編集 ›" }

      expect(page).to have_css "h1", text: "月曜日の定期注文"
      expect(page).to have_checked_field "利用する", visible: :all
      expect(page).to have_checked_field "ヘルシー", visible: :all
      expect(page).to have_checked_field "2個", visible: :all
      expect(page).to have_select "配達エリア", selected: "渋谷区神南一丁目（150-0041）"
      expect(page).to have_field "配達先住所", with: "渋谷区神南1-2-3 ○○ビル 5F"
    end

    it "「停止する」にして保存すると、一覧の行が「停止中」になり、入った注文が残る案内が出る" do
      log_in_as_user
      create(:subscription, user: User.find_by!(email: "taro@example.com"), day_of_week: 1, bento_type: "healthy",
                            quantity: 2)
      visit subscriptions_path
      within("li", text: "月") { click_link "編集 ›" }
      choose "停止する"
      expect(page).to have_text "「停止する」で保存すると"
      accept_confirm("この内容で保存します。よろしいですか？") { click_button "この内容で保存する" }

      expect(page).to have_text "定期注文を停止しました。すでに入った注文は、そのまま届きます。"
      within("li", text: "月") { expect(page).to have_text "ヘルシー 2個 停止中" }
    end

    it "「停止する」で保存したあとの案内の「マイページ」を押すと、マイページに移る" do
      user = log_in_as_user
      subscription = create(:subscription, user: user, day_of_week: 1)
      visit edit_subscription_path(subscription)
      choose "停止する"
      accept_confirm { click_button "この内容で保存する" }

      # タブバーにも「マイページ」があるので、案内の中のリンクを押す
      within("[role='status']", text: "定期注文を停止しました") { click_link "マイページ", exact: true }

      expect(page).to have_css "h1", text: "マイページ"
      expect(page).to have_current_path mypage_path
    end

    it "「利用する」で保存したあとの案内には、「マイページ」のリンクは出ない" do
      user = log_in_as_user
      subscription = create(:subscription, user: user, day_of_week: 1)
      visit edit_subscription_path(subscription)
      accept_confirm { click_button "この内容で保存する" }

      expect(page).to have_css "[role='status']", exact_text: "定期注文を保存しました"
      expect(page).to have_link "マイページ", count: 1
    end

    it "停止中の設定を「利用する」にし、内容を変えて保存すると、一覧の行に変えた内容と「利用中」が出る" do
      delivery_area = create(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500041")
      log_in_as_user
      subscription = create(:subscription, user: User.find_by!(email: "taro@example.com"), day_of_week: 3,
                                           bento_type: "japanese", quantity: 1, active: false,
                                           delivery_area: delivery_area)
      visit edit_subscription_path(subscription)
      expect(page).to have_css "h1", text: "水曜日の定期注文"
      choose "利用する"
      choose "中華"
      choose "3個"
      fill_in "配達先住所", with: "渋谷区神南4-5-6"
      accept_confirm { click_button "この内容で保存する" }

      expect(page).to have_text "定期注文を保存しました"
      within("li", text: "水") { expect(page).to have_text(/中華 3個 利用中\s+渋谷区神南一丁目・渋谷区神南4-5-6/) }
    end

    it "配達先住所を空にして保存すると、理由が出て、設定は元のまま" do
      log_in_as_user
      subscription = create(:subscription, user: User.find_by!(email: "taro@example.com"), day_of_week: 1,
                                           bento_type: "healthy", delivery_address: "渋谷区神南1-2-3")
      visit edit_subscription_path(subscription)
      expect(page).to have_css "h1", text: "月曜日の定期注文"
      choose "和食"
      fill_in "配達先住所", with: ""
      accept_confirm { click_button "この内容で保存する" }

      expect(page).to have_text "入力内容を確認してください（1件）"
      expect(page).to have_text "配達先住所を入力してください"
      expect(page).to have_css "h1", text: "月曜日の定期注文"
      expect(page).to have_checked_field "和食", visible: :all
      expect(subscription.reload).to have_attributes(bento_type: "healthy", delivery_address: "渋谷区神南1-2-3")
    end

    it "配達エリアが無効になった設定は、配達エリアを選び直すまで保存できない" do
      delivery_area = create(:delivery_area, name: "渋谷区宇田川町", postal_code: "1500042")
      create(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500041")
      log_in_as_user
      subscription = create(:subscription, user: User.find_by!(email: "taro@example.com"), day_of_week: 1,
                                           delivery_area: delivery_area)
      delivery_area.update!(active: false)
      visit edit_subscription_path(subscription)
      expect(page).to have_select "配達エリア", selected: "選択してください"
      choose "停止する"
      accept_confirm { click_button "この内容で保存する" }
      expect(page).to have_text "配達エリアを選択してください"
      expect(subscription.reload).to be_active

      select "渋谷区神南一丁目（150-0041）", from: "配達エリア"
      accept_confirm { click_button "この内容で保存する" }
      expect(page).to have_text "定期注文を停止しました"
    end

    it "フォームに曜日の項目を足して送っても、曜日は変わらない" do
      log_in_as_user
      subscription = create(:subscription, user: User.find_by!(email: "taro@example.com"), day_of_week: 1)
      visit edit_subscription_path(subscription)
      expect(page).to have_css "h1", text: "月曜日の定期注文"
      page.execute_script(<<~JS)
        document.querySelector("form[action='/subscriptions/#{subscription.id}']").insertAdjacentHTML(
          "beforeend", '<input type="hidden" name="subscription[day_of_week]" value="2">'
        )
      JS
      accept_confirm { click_button "この内容で保存する" }

      expect(page).to have_text "定期注文を保存しました"
      expect(subscription.reload.day_of_week).to eq 1
    end

    # テストの環境では、404 のときに Rails の例外の画面が出る（本番では public/404.html が出る）
    it "ほかの利用者の設定の編集の画面は開けない（404）" do
      subscription = create(:subscription, user: create(:user, email: "hanako@example.com"), day_of_week: 1)
      log_in_as_user
      visit edit_subscription_path(subscription)

      expect(page).to have_text "ActiveRecord::RecordNotFound"
      expect(page).to have_no_field "配達先住所"
    end

    it "自分の設定のフォームの送り先を、ほかの利用者の設定に書き換えて送っても、更新されない（404）" do
      others = create(:subscription, user: create(:user, email: "hanako@example.com"), day_of_week: 1,
                                     bento_type: "japanese")
      log_in_as_user
      mine = create(:subscription, user: User.find_by!(email: "taro@example.com"), day_of_week: 1)
      visit edit_subscription_path(mine)
      expect(page).to have_css "h1", text: "月曜日の定期注文"
      # Turbo を切って送る（テストの環境の例外の画面は、Turbo の送信では出ないので、送り終わったことを画面で待てない）
      page.execute_script(<<~JS)
        const form = document.querySelector("form[action='/subscriptions/#{mine.id}']")
        form.action = "/subscriptions/#{others.id}"
        form.dataset.turbo = "false"
      JS
      choose "中華"
      click_button "この内容で保存する"

      expect(page).to have_text "ActiveRecord::RecordNotFound"
      expect(others.reload.bento_type).to eq "japanese"
    end

    it "一覧にも編集の画面にも、削除のボタンが無い" do
      log_in_as_user
      subscription = create(:subscription, user: User.find_by!(email: "taro@example.com"), day_of_week: 1)
      visit subscriptions_path
      expect(page).to have_link "編集 ›"
      expect(page).to have_no_button "削除"
      expect(page).to have_no_link "削除"

      visit edit_subscription_path(subscription)
      expect(page).to have_css "h1", text: "月曜日の定期注文"
      expect(page).to have_no_button "削除"
      expect(page).to have_no_link "削除"
    end

    # テストの環境では、ルートが無いときに Rails の例外の画面が出る（本番では public/404.html が出る）
    it "編集のフォームを削除の送信（DELETE）に書き換えて送っても、削除の URL が無いので、設定は消えない" do
      log_in_as_user
      subscription = create(:subscription, user: User.find_by!(email: "taro@example.com"), day_of_week: 1)
      visit edit_subscription_path(subscription)
      expect(page).to have_css "h1", text: "月曜日の定期注文"
      page.execute_script(<<~JS)
        const form = document.querySelector("form[action='/subscriptions/#{subscription.id}']")
        form.querySelector("input[name='_method']").value = "delete"
        form.dataset.turbo = "false"
      JS
      click_button "この内容で保存する"

      expect(page).to have_text "No route matches [DELETE]"
      expect(Subscription.count).to eq 1
    end
  end
end

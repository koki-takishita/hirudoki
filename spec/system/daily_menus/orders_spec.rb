require "rails_helper"

RSpec.describe "注文の入力" do
  describe "2026/12/03（木）9:00 に、12/3 の「鮭の塩焼き弁当」（600円・提供数上限 10）の献立があるとき" do
    before do
      travel_to Time.zone.local(2026, 12, 3, 9, 0, 0)
      bento = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese", price: 600)
      create(:daily_menu, bento: bento, served_on: Date.new(2026, 12, 3), capacity: 10)
      create(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500041")
    end

    # before で作った、12/3 の「鮭の塩焼き弁当」の献立
    def salmon_menu
      DailyMenu.joins(:bento).find_by!(served_on: Date.new(2026, 12, 3), bentos: { name: "鮭の塩焼き弁当" })
    end

    it "ログインせずに献立の詳細の「この弁当を注文する」を押すと、ログインの画面に移り、ログインすると注文の入力に戻る" do
      create(:user, email: "taro@example.com", password: "user-password1")
      visit daily_menu_path(salmon_menu)
      click_link "この弁当を注文する", exact: true

      expect(page).to have_css "h1", text: "ログイン"
      expect(page).to have_text "ログインしてください"

      fill_in "メールアドレス", with: "taro@example.com"
      fill_in "パスワード", with: "user-password1"
      click_button "ログインする"

      expect(page).to have_css "h1", text: "注文の入力"
      expect(page).to have_current_path new_daily_menu_order_path(salmon_menu)
    end

    it "ログインして献立の詳細の「この弁当を注文する」を押すと、注文の入力に移る" do
      log_in_as_user
      visit daily_menu_path(salmon_menu)
      click_link "この弁当を注文する", exact: true

      expect(page).to have_css "h1", text: "注文の入力"
      expect(page).to have_current_path new_daily_menu_order_path(salmon_menu)
    end

    it "注文の入力には、弁当の名前と価格（税抜・税込）、提供日・注文受付・受付期限が出る" do
      log_in_as_user
      visit new_daily_menu_order_path(salmon_menu)

      expect(page).to have_css "h1", text: "注文の入力"
      expect(page).to have_text "鮭の塩焼き弁当"
      expect(page).to have_text "¥600 税抜（税込 ¥648）"
      expect(find("dt", text: "提供日").sibling("dd")).to have_text "2026年12月3日（木）", exact: true
      expect(find("dt", text: "注文受付").sibling("dd")).to have_text "受付中（残り 10 個）", exact: true
      expect(find("dt", text: "受付期限").sibling("dd")).to have_text "2026年12月3日（木）10:00 まで", exact: true
    end

    it "初めて注文する人には、個数は1個、配達エリアと配達先住所は空で、1個の分の小計と合計（税込）が出る" do
      # 別の利用者の注文の配達エリアと配達先住所は、初期値に入らない
      create(:order, user: create(:user), daily_menu: salmon_menu, delivery_area: DeliveryArea.sole,
                     delivery_address: "新宿区西新宿2-8-1")
      log_in_as_user
      visit new_daily_menu_order_path(salmon_menu)

      expect(page).to have_checked_field "1個", visible: :all
      expect(page).to have_select "配達エリア", selected: "選択してください"
      expect(page).to have_field "配達先住所", with: ""
      expect(page).to have_no_text "前回の注文の内容を入れています"
      expect(find("dt", text: "小計").sibling("dd")).to have_text "¥600", exact: true
      expect(find("dt", text: "合計（税込）").sibling("dd")).to have_text "¥648", exact: true
      expect(page).to have_text "注文したあとも、2026年12月3日（木）10:00 までは、マイページからキャンセル・個数の変更ができます。"
      expect(page).to have_text "お支払いは月末締めの請求書払いです。"
    end

    it "個数を選び直すと、小計と合計（税込）が、選んだ個数の金額に切り替わる" do
      log_in_as_user
      visit new_daily_menu_order_path(salmon_menu)
      choose "2個"

      # 600円 × 2個 ＝ 1,200円。消費税 96円を足して 1,296円
      expect(find("dt", text: "小計").sibling("dd")).to have_text "¥1,200", exact: true
      expect(find("dt", text: "合計（税込）").sibling("dd")).to have_text "¥1,296", exact: true

      choose "3個"

      # 600円 × 3個 ＝ 1,800円。消費税 144円を足して 1,944円
      expect(find("dt", text: "小計").sibling("dd")).to have_text "¥1,800", exact: true
      expect(find("dt", text: "合計（税込）").sibling("dd")).to have_text "¥1,944", exact: true
    end

    it "タブバーは「献立」だけが現在地になる" do
      log_in_as_user
      visit new_daily_menu_order_path(salmon_menu)

      expect(page).to have_css "h1", text: "注文の入力"
      expect(page).to have_css "a[aria-current='page']", text: "献立"
      expect(page).to have_css "a[aria-current='page']", count: 1
    end

    it "「‹ 献立の詳細へ」を押すと、献立の詳細に戻る" do
      log_in_as_user
      visit new_daily_menu_order_path(salmon_menu)
      click_link "‹ 献立の詳細へ", exact: true

      expect(page).to have_css "h1", text: "鮭の塩焼き弁当"
      expect(page).to have_current_path daily_menu_path(salmon_menu)
    end

    it "配達エリアと配達先住所を空のまま注文すると、理由が出て、選んだ個数（2個）は残り、注文されない" do
      log_in_as_user
      visit new_daily_menu_order_path(salmon_menu)
      choose "2個"
      accept_confirm("この内容で注文します。よろしいですか？") { click_button "注文する" }

      expect(page).to have_text "入力内容を確認してください（2件）"
      expect(page).to have_text "配達エリアを選択してください"
      expect(page).to have_text "配達先住所を入力してください"
      expect(page).to have_checked_field "2個", visible: :all
      expect(find("dt", text: "合計（税込）").sibling("dd")).to have_text "¥1,296", exact: true
      expect(Order.count).to eq 0
    end

    it "配達エリアだけ選ばずに注文すると、入力した配達先住所は残る" do
      log_in_as_user
      visit new_daily_menu_order_path(salmon_menu)
      fill_in "配達先住所", with: "渋谷区神南1-2-3 ○○ビル 5F"
      accept_confirm { click_button "注文する" }

      expect(page).to have_text "入力内容を確認してください（1件）"
      expect(page).to have_text "配達エリアを選択してください"
      expect(page).to have_field "配達先住所", with: "渋谷区神南1-2-3 ○○ビル 5F"
      expect(Order.count).to eq 0
    end

    it "個数・配達エリア・配達先住所を入れて注文し、確認ダイアログで OK すると、注文詳細に移り、金額の内訳が出る" do
      # 注文が、先に登録した別の利用者ではなく、ログインした利用者のものになることを確かめる
      create(:order, user: create(:user), daily_menu: salmon_menu, delivery_address: "新宿区西新宿2-8-1")
      user = log_in_as_user
      visit new_daily_menu_order_path(salmon_menu)
      choose "2個"
      select "渋谷区神南一丁目（150-0041）", from: "配達エリア"
      fill_in "配達先住所", with: "渋谷区神南1-2-3 ○○ビル 5F"
      accept_confirm("この内容で注文します。よろしいですか？") { click_button "注文する" }

      expect(page).to have_css "h1", text: "注文詳細"
      expect(page).to have_text "注文を受け付けました"
      # sole は、ちょうど1件でなければ例外になる。別の利用者の注文は、先にあった1件のまま
      expect(page).to have_current_path order_path(user.orders.sole)
      expect(Order.where.not(user: user).sole.delivery_address).to eq "新宿区西新宿2-8-1"
      expect(page).to have_text "ステータス\n注文済"
      expect(page).to have_text "個数\n2個\n配達エリア\n渋谷区神南一丁目（150-0041）\n配達先住所\n渋谷区神南1-2-3 ○○ビル 5F"
      # 小計は 600円 × 2個。消費税は 1,200円の 8%
      expect(page).to have_text "単価（税抜）\n¥600\n割引額（1個あたり）\n¥0\n小計\n¥1,200\n消費税\n¥96\n合計（税込）\n¥1,296"
    end

    it "注文したあとに、もう一度注文の入力を開くと、前回の配達エリアと配達先住所が入っていて、残りが 8 個に減っている" do
      log_in_as_user
      visit new_daily_menu_order_path(salmon_menu)
      choose "2個"
      select "渋谷区神南一丁目（150-0041）", from: "配達エリア"
      fill_in "配達先住所", with: "渋谷区神南1-2-3 ○○ビル 5F"
      accept_confirm { click_button "注文する" }
      expect(page).to have_css "h1", text: "注文詳細"

      visit new_daily_menu_order_path(salmon_menu)

      expect(page).to have_select "配達エリア", selected: "渋谷区神南一丁目（150-0041）"
      expect(page).to have_field "配達先住所", with: "渋谷区神南1-2-3 ○○ビル 5F"
      expect(page).to have_text "配達エリアと住所は、前回の注文の内容を入れています"
      # 個数は、前回の 2個ではなく 1個に戻る
      expect(page).to have_checked_field "1個", visible: :all
      # 上限 10 − 注文した 2個
      expect(find("dt", text: "注文受付").sibling("dd")).to have_text "受付中（残り 8 個）", exact: true
    end

    it "同じ提供日に 2個の注文がある利用者が 2個を注文すると、あと1個までと個数の下に出て、注文されない" do
      user = log_in_as_user
      western_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3),
                                         bento: create(:bento, name: "デミグラスハンバーグ弁当", bento_type: "western"))
      create(:order, user: user, daily_menu: western_menu, quantity: 2)
      visit new_daily_menu_order_path(salmon_menu)
      choose "2個"
      accept_confirm { click_button "注文する" }

      expect(page).to have_text "入力内容を確認してください（1件）"
      within "fieldset", text: "個数" do
        expect(page).to have_text "同じ提供日の注文は、合わせて3個までです。この日はすでに2個注文しているため、あと1個まで注文できます"
      end
      expect(page).to have_checked_field "2個", visible: :all
      # 先にあった1件のまま
      expect(Order.count).to eq 1
    end

    it "残数 1 の献立に 2個を注文すると、あと1個までと個数の下に出て、注文されない。1個に選び直すと注文できる" do
      user = log_in_as_user
      # 上限 10 − ほかの利用者の注文 9個（3個 × 3人）＝ 残数 1
      create_list(:order, 3, daily_menu: salmon_menu, quantity: 3)
      visit new_daily_menu_order_path(salmon_menu)
      choose "2個"
      select "渋谷区神南一丁目（150-0041）", from: "配達エリア"
      fill_in "配達先住所", with: "渋谷区神南1-2-3 ○○ビル 5F"
      accept_confirm { click_button "注文する" }

      within "fieldset", text: "個数" do
        expect(page).to have_text "残りが足りないため、2個は注文できません。あと1個まで注文できます"
      end
      expect(user.orders.count).to eq 0

      choose "1個"
      accept_confirm { click_button "注文する" }

      expect(page).to have_css "h1", text: "注文詳細"
      expect(page).to have_text "個数\n1個"
    end

    it "売り切れの献立の注文の入力は、「受付終了（売り切れ）」と出て、注文すると売り切れと出て、注文されない" do
      user = log_in_as_user
      # 上限 2 に、定期注文由来の 3個が入っている。残数は 0（マイナスにしない）
      salmon_menu.update!(capacity: 2)
      create(:order, daily_menu: salmon_menu, quantity: 3, subscription: create(:subscription))
      visit new_daily_menu_order_path(salmon_menu)

      expect(find("dt", text: "注文受付").sibling("dd")).to have_text "受付終了（売り切れ）", exact: true

      select "渋谷区神南一丁目（150-0041）", from: "配達エリア"
      fill_in "配達先住所", with: "渋谷区神南1-2-3 ○○ビル 5F"
      accept_confirm { click_button "注文する" }

      expect(page).to have_text "入力内容を確認してください（1件）"
      expect(page).to have_text "売り切れのため、注文できません"
      expect(user.orders.count).to eq 0
    end

    it "注文の入力を 9:59 に開き、10:00:01 に注文すると、理由と「受付終了」が出て、入力した値は残り、注文されない" do
      travel_to Time.zone.local(2026, 12, 3, 9, 59, 0)
      log_in_as_user
      visit new_daily_menu_order_path(salmon_menu)
      choose "2個"
      select "渋谷区神南一丁目（150-0041）", from: "配達エリア"
      fill_in "配達先住所", with: "渋谷区神南1-2-3 ○○ビル 5F"
      travel_to Time.zone.local(2026, 12, 3, 10, 0, 1)
      accept_confirm { click_button "注文する" }

      expect(page).to have_text "入力内容を確認してください（1件）"
      expect(page).to have_text "受付期限を過ぎたため、注文できません"
      expect(find("dt", text: "注文受付").sibling("dd")).to have_text "受付終了", exact: true
      expect(page).to have_checked_field "2個", visible: :all
      expect(page).to have_select "配達エリア", selected: "渋谷区神南一丁目（150-0041）"
      expect(page).to have_field "配達先住所", with: "渋谷区神南1-2-3 ○○ビル 5F"
      expect(Order.count).to eq 0
    end

    # 締切を過ぎた献立の詳細は 404 になるので、献立一覧へ戻す
    it "締切を過ぎて断られたあとの画面は、「‹ 献立の詳細へ」の代わりに「‹ 献立一覧へ」が出て、押すと献立一覧に移る" do
      travel_to Time.zone.local(2026, 12, 3, 9, 59, 0)
      log_in_as_user
      visit new_daily_menu_order_path(salmon_menu)
      travel_to Time.zone.local(2026, 12, 3, 10, 0, 1)
      accept_confirm { click_button "注文する" }

      expect(page).to have_text "受付期限を過ぎたため、注文できません"
      expect(page).to have_no_link "‹ 献立の詳細へ"

      click_link "‹ 献立一覧へ", exact: true

      # 当日（12/3）の締切を過ぎているので、献立一覧の先頭は翌日
      expect(page).to have_css "h1", text: "2026年12月4日（金）の献立"
      expect(page).to have_current_path root_path
    end

    it "10:00:00 ちょうどに注文すると、受け付ける" do
      log_in_as_user
      visit new_daily_menu_order_path(salmon_menu)
      select "渋谷区神南一丁目（150-0041）", from: "配達エリア"
      fill_in "配達先住所", with: "渋谷区神南1-2-3 ○○ビル 5F"
      travel_to Time.zone.local(2026, 12, 3, 10, 0, 0)
      accept_confirm { click_button "注文する" }

      expect(page).to have_css "h1", text: "注文詳細"
      expect(page).to have_text "注文を受け付けました"
      expect(Order.count).to eq 1
    end

    it "無効な配達エリアは、配達エリアの選択肢に出ない" do
      create(:delivery_area, name: "新宿区西新宿二丁目", postal_code: "1600023", active: false)
      log_in_as_user
      visit new_daily_menu_order_path(salmon_menu)

      expect(page).to have_select "配達エリア", options: ["選択してください", "渋谷区神南一丁目（150-0041）"]
    end

    it "直近の注文の配達エリアが無効になっていると、配達エリアも配達先住所も空で出る" do
      user = log_in_as_user
      create(:order, user: user, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 2)),
                     delivery_area: create(:delivery_area, name: "新宿区西新宿二丁目", active: false),
                     delivery_address: "新宿区西新宿2-8-1")
      visit new_daily_menu_order_path(salmon_menu)

      expect(page).to have_select "配達エリア", selected: "選択してください"
      expect(page).to have_field "配達先住所", with: ""
      expect(page).to have_no_text "前回の注文の内容を入れています"
    end

    it "ログインせずに注文の入力の URL を開くと、ログインの画面に移る" do
      visit new_daily_menu_order_path(salmon_menu)

      expect(page).to have_css "h1", text: "ログイン"
      expect(page).to have_current_path new_session_path
      expect(page).to have_text "ログインしてください"
    end

    # テスト環境は、404 の画面の代わりに例外の詳しい画面を出す（404 の画面そのものは error_pages_spec で確かめる）
    it "非販売の弁当の献立の注文の入力は、404 になる（販売中の弁当の献立は開ける）" do
      log_in_as_user
      not_for_sale_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3),
                                              bento: create(:bento, name: "デミグラスハンバーグ弁当", bento_type: "western",
                                                                    for_sale: false))
      visit new_daily_menu_order_path(not_for_sale_menu)

      expect(page).to have_text "ActiveRecord::RecordNotFound"
      expect(page).to have_no_text "デミグラスハンバーグ弁当"

      visit new_daily_menu_order_path(salmon_menu)

      expect(page).to have_css "h1", text: "注文の入力"
    end

    it "当日の献立の注文の入力は、10:00:00 ちょうどは開けて、10:00:01 は 404 になる" do
      log_in_as_user
      travel_to Time.zone.local(2026, 12, 3, 10, 0, 0)
      visit new_daily_menu_order_path(salmon_menu)

      expect(page).to have_css "h1", text: "注文の入力"

      travel_to Time.zone.local(2026, 12, 3, 10, 0, 1)
      visit new_daily_menu_order_path(salmon_menu)

      expect(page).to have_text "ActiveRecord::RecordNotFound"
      expect(page).to have_no_css "h1", text: "注文の入力"
    end

    it "14日先（12/17）の献立の注文の入力は開けて、15日先（12/18）の献立は 404 になる" do
      log_in_as_user
      last_day_menu = create(:daily_menu, bento: salmon_menu.bento, served_on: Date.new(2026, 12, 17))
      far_menu = create(:daily_menu, bento: salmon_menu.bento, served_on: Date.new(2026, 12, 18))
      visit new_daily_menu_order_path(last_day_menu)

      expect(page).to have_css "h1", text: "注文の入力"

      visit new_daily_menu_order_path(far_menu)

      expect(page).to have_text "ActiveRecord::RecordNotFound"
      expect(page).to have_no_css "h1", text: "注文の入力"
    end

    it "無い ID の献立の注文の入力は、404 になる" do
      log_in_as_user
      visit new_daily_menu_order_path(0)

      expect(page).to have_text "ActiveRecord::RecordNotFound"
    end
  end
end

require "rails_helper"

RSpec.describe "日別献立の管理" do
  context "ログインしていないとき" do
    it "日別献立の一覧を開けず、ログインの画面に移る" do
      visit admin_daily_menus_path

      expect(page).to have_current_path new_admin_session_path
      expect(page).to have_text "ログインしてください"
    end

    it "日別献立の登録の画面を開けず、ログインの画面に移る" do
      visit new_admin_daily_menu_path

      expect(page).to have_current_path new_admin_session_path
      expect(page).to have_text "ログインしてください"
    end
  end

  context "ログインしているとき" do
    it "サイドバーの「日別献立」を押すと一覧に移り、1件もないと「日別献立はまだ登録されていません」と出る" do
      log_in_as_admin
      click_link "日別献立", exact: true

      expect(page).to have_css "h1", exact_text: "日別献立"
      expect(page).to have_text "日別献立はまだ登録されていません"
    end

    it "何も入れずに保存すると、項目ごとに理由が出て、登録されない" do
      log_in_as_admin
      visit admin_daily_menus_path
      click_link "＋ 献立を登録する", exact: true

      expect(page).to have_css "h1", text: "日別献立の登録"

      click_button "保存する"

      expect(page).to have_text "入力内容を確認してください（3件）"
      expect(page).to have_text "提供日を入力してください"
      expect(page).to have_text "弁当を選択してください"
      expect(page).to have_text "提供数上限を入力してください"

      visit admin_daily_menus_path

      expect(page).to have_text "日別献立はまだ登録されていません"
    end

    it "提供日・弁当・提供数上限を入れて登録すると、一覧にその献立が出る" do
      create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese")
      log_in_as_admin
      visit admin_daily_menus_path
      click_link "＋ 献立を登録する", exact: true

      expect(page).to have_css "h1", text: "日別献立の登録"

      fill_in "提供日", with: Date.new(2026, 12, 8)
      select "鮭の塩焼き弁当（和食）", from: "弁当"
      fill_in "提供数上限", with: "20"
      click_button "保存する"

      expect(page).to have_text "日別献立を登録しました"
      within "tr", text: "鮭の塩焼き弁当" do
        expect(page).to have_css "td", exact_text: "2026年12月8日（火）"
        expect(page).to have_css "td", exact_text: "和食"
        expect(page).to have_css "td", exact_text: "20"
      end
    end

    it "同じ提供日に、同じ弁当タイプの献立をもう1件登録しようとすると、理由が出て、登録されない" do
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese", position: 10)
      create(:bento, name: "鶏の照り焼き弁当", bento_type: "japanese", position: 20)
      create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 8))
      log_in_as_admin
      visit new_admin_daily_menu_path

      fill_in "提供日", with: Date.new(2026, 12, 8)
      select "鶏の照り焼き弁当（和食）", from: "弁当"
      fill_in "提供数上限", with: "15"
      click_button "保存する"

      expect(page).to have_text "入力内容を確認してください（1件）"
      expect(page).to have_css ".field-error", exact_text: "同じ弁当タイプの献立が、この提供日にすでに登録されています"

      visit admin_daily_menus_path

      expect(page).to have_css "td", exact_text: "鮭の塩焼き弁当"
      expect(page).to have_no_css "td", exact_text: "鶏の照り焼き弁当"
    end

    it "入力エラーのとき、入力した値が残る" do
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese", position: 10)
      create(:bento, name: "鶏の照り焼き弁当", bento_type: "japanese", position: 20)
      create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 8))
      log_in_as_admin
      visit new_admin_daily_menu_path

      fill_in "提供日", with: Date.new(2026, 12, 8)
      select "鶏の照り焼き弁当（和食）", from: "弁当"
      fill_in "提供数上限", with: "15"
      click_button "保存する"

      expect(page).to have_css ".field-error", exact_text: "同じ弁当タイプの献立が、この提供日にすでに登録されています"
      expect(page).to have_field "提供日", with: "2026-12-08"
      expect(page).to have_select "弁当", selected: "鶏の照り焼き弁当（和食）"
      expect(page).to have_field "提供数上限", with: "15"
    end

    it "編集で提供数上限を変えて保存すると、一覧の提供数上限が変わる" do
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese")
      create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 8), capacity: 20)
      log_in_as_admin
      visit admin_daily_menus_path
      click_link "2026年12月8日（火）の鮭の塩焼き弁当を編集", exact: true

      expect(page).to have_css "h1", text: "日別献立の編集"

      fill_in "提供数上限", with: "30"
      click_button "保存する"

      expect(page).to have_text "日別献立を更新しました"
      within "tr", text: "鮭の塩焼き弁当" do
        expect(page).to have_css "td", exact_text: "30"
      end
    end

    it "削除を押して確認ダイアログで OK すると、一覧から消える" do
      salmon = create(:bento, name: "鮭の塩焼き弁当")
      create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 8))
      log_in_as_admin
      visit admin_daily_menus_path

      expect(page).to have_css "td", exact_text: "鮭の塩焼き弁当"

      accept_confirm "2026年12月8日（火）の「鮭の塩焼き弁当」を削除します。よろしいですか？" do
        click_button "2026年12月8日（火）の鮭の塩焼き弁当を削除"
      end

      expect(page).to have_text "日別献立を削除しました"
      expect(page).to have_text "日別献立はまだ登録されていません"
    end

    it "注文がある日別献立は削除できず、理由が出て、行は残る（キャンセル済みの注文でも）" do
      salmon = create(:bento, name: "鮭の塩焼き弁当")
      daily_menu = create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 8))
      create(:order, daily_menu: daily_menu, status: "canceled")
      log_in_as_admin
      visit admin_daily_menus_path

      expect(page).to have_css "td", exact_text: "鮭の塩焼き弁当"

      accept_confirm "2026年12月8日（火）の「鮭の塩焼き弁当」を削除します。よろしいですか？" do
        click_button "2026年12月8日（火）の鮭の塩焼き弁当を削除"
      end

      expect(page).to have_text "注文があるため、削除できません"
      expect(page).to have_css "td", exact_text: "鮭の塩焼き弁当"
    end

    it "登録した内容が、編集の画面に入っている" do
      create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese", position: 10)
      create(:bento, name: "デミグラスハンバーグ弁当", bento_type: "western", position: 20)
      log_in_as_admin
      visit new_admin_daily_menu_path
      fill_in "提供日", with: Date.new(2026, 12, 8)
      select "デミグラスハンバーグ弁当（洋食）", from: "弁当"
      fill_in "提供数上限", with: "20"
      click_button "保存する"
      expect(page).to have_text "日別献立を登録しました"
      click_link "2026年12月8日（火）のデミグラスハンバーグ弁当を編集", exact: true

      expect(page).to have_css "h1", text: "日別献立の編集"
      expect(page).to have_field "提供日", with: "2026-12-08"
      expect(page).to have_select "弁当", selected: "デミグラスハンバーグ弁当（洋食）"
      expect(page).to have_field "提供数上限", with: "20"
    end

    it "編集で入力エラーになると、理由が出て、献立は元のまま" do
      salmon = create(:bento, name: "鮭の塩焼き弁当")
      create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 8), capacity: 20)
      log_in_as_admin
      visit admin_daily_menus_path
      click_link "2026年12月8日（火）の鮭の塩焼き弁当を編集", exact: true

      expect(page).to have_css "h1", text: "日別献立の編集"

      fill_in "提供数上限", with: "10000"
      click_button "保存する"

      expect(page).to have_text "提供数上限は9999以下の値にしてください"

      visit admin_daily_menus_path

      within "tr", text: "鮭の塩焼き弁当" do
        expect(page).to have_css "td", exact_text: "20"
      end
    end

    it "注文がある献立の編集では、提供日と弁当の欄を変えられず、理由が出る（キャンセル済みの注文でも）" do
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese")
      daily_menu = create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 8), capacity: 20)
      create(:order, daily_menu: daily_menu, status: "canceled")
      log_in_as_admin
      visit admin_daily_menus_path
      click_link "2026年12月8日（火）の鮭の塩焼き弁当を編集", exact: true

      expect(page).to have_css "h1", text: "日別献立の編集"
      expect(page).to have_field "提供日", with: "2026-12-08", disabled: true
      expect(page).to have_select "弁当", selected: "鮭の塩焼き弁当（和食）", disabled: true
      expect(page).to have_text "注文があるため、変更できません", count: 2
      expect(page).to have_field "提供数上限", with: "20", disabled: false
    end

    it "注文が無い献立の編集では、提供日と弁当の欄を変えられる" do
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese")
      create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 8), capacity: 20)
      log_in_as_admin
      visit admin_daily_menus_path
      click_link "2026年12月8日（火）の鮭の塩焼き弁当を編集", exact: true

      expect(page).to have_css "h1", text: "日別献立の編集"
      expect(page).to have_field "提供日", with: "2026-12-08", disabled: false
      expect(page).to have_select "弁当", selected: "鮭の塩焼き弁当（和食）", disabled: false
      expect(page).to have_no_text "注文があるため、変更できません"
    end

    it "注文がある献立でも、提供数上限は変えられる（手動注文の合計 3個とちょうど同じ 3 にできる）" do
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese")
      daily_menu = create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 8), capacity: 20)
      create(:order, daily_menu: daily_menu, quantity: 3)
      log_in_as_admin
      visit admin_daily_menus_path
      click_link "2026年12月8日（火）の鮭の塩焼き弁当を編集", exact: true

      expect(page).to have_css "h1", text: "日別献立の編集"

      fill_in "提供数上限", with: "3"
      click_button "保存する"

      expect(page).to have_text "更新しました"
      within "tr", text: "鮭の塩焼き弁当" do
        expect(page).to have_css "td", exact_text: "2026年12月8日（火）"
        expect(page).to have_css "td", exact_text: "3"
      end
    end

    it "提供数上限を、手動注文の合計（3個）より小さい 2 にすると、理由が出て、献立は元のまま" do
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese")
      daily_menu = create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 8), capacity: 20)
      create(:order, daily_menu: daily_menu, quantity: 3)
      log_in_as_admin
      visit edit_admin_daily_menu_path(daily_menu)

      fill_in "提供数上限", with: "2"
      click_button "保存する"

      expect(page).to have_text "入力内容を確認してください（1件）"
      expect(page).to have_text "提供数上限は、受け付けた手動注文の合計（3個）以上にしてください"
      expect(page).to have_field "提供日", with: "2026-12-08", disabled: true
      expect(page).to have_field "提供数上限", with: "2"

      visit admin_daily_menus_path

      within "tr", text: "鮭の塩焼き弁当" do
        expect(page).to have_css "td", exact_text: "20"
      end
    end

    it "編集の画面を開いたあとに注文が入ると、提供日を変えて保存しても、理由が出て、提供日の欄は元の日付のまま変えられなくなる" do
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese")
      daily_menu = create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 8), capacity: 20)
      log_in_as_admin
      visit edit_admin_daily_menu_path(daily_menu)

      expect(page).to have_field "提供日", with: "2026-12-08", disabled: false

      create(:order, daily_menu: daily_menu)
      fill_in "提供日", with: Date.new(2026, 12, 9)
      click_button "保存する"

      expect(page).to have_text "注文があるため、提供日は変更できません"
      expect(page).to have_field "提供日", with: "2026-12-08", disabled: true
      expect(daily_menu.reload.served_on).to eq Date.new(2026, 12, 8)
    end

    it "弁当の選択肢は表示順に並び、非販売の弁当には「非販売」と付く" do
      create(:bento, name: "ナポリタン弁当", bento_type: "western", position: 50, for_sale: false)
      create(:bento, name: "デミグラスハンバーグ弁当", bento_type: "western", position: 20)
      create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese", position: 10)
      log_in_as_admin
      visit new_admin_daily_menu_path

      expect(page).to have_select "弁当", options: [
        "選択してください", "鮭の塩焼き弁当（和食）", "デミグラスハンバーグ弁当（洋食）", "ナポリタン弁当（洋食・非販売）"
      ]
    end

    it "一覧は提供日の新しい順、同じ提供日の中は弁当の表示順の小さい順に並ぶ" do
      chinese = create(:bento, name: "中華弁当", bento_type: "chinese", position: 30)
      salmon = create(:bento, name: "鮭弁当", bento_type: "japanese", position: 10)
      hamburg = create(:bento, name: "ハンバーグ弁当", bento_type: "western", position: 20)
      create(:daily_menu, bento: chinese, served_on: Date.new(2026, 12, 8))
      create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 8))
      create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 9))
      create(:daily_menu, bento: hamburg, served_on: Date.new(2026, 12, 8))
      log_in_as_admin
      visit admin_daily_menus_path

      expect(page).to have_text(
        /2026年12月9日（水）\s*鮭弁当.*2026年12月8日（火）\s*鮭弁当.*2026年12月8日（火）\s*ハンバーグ弁当.*2026年12月8日（火）\s*中華弁当/m
      )
    end

    it "21件あると、1ページ目に20件が出て、「次へ」で残りの1件が出る" do
      salmon = create(:bento, name: "鮭弁当")
      # 提供日の新しい順に並ぶので、12月21日が先頭、12月1日が最後
      (1..21).each do |day|
        create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, day))
      end
      log_in_as_admin
      click_link "日別献立", exact: true
      expect(page).to have_text "1 / 2 ページ"
      expect(page).to have_text "2026年12月2日（水）"
      expect(page).to have_no_text "2026年12月1日（火）"
      click_link "次へ ›", exact: true

      expect(page).to have_text "2 / 2 ページ"
      expect(page).to have_text "2026年12月1日（火）"
      expect(page).to have_no_text "2026年12月2日（水）"
    end

    it "20件ちょうどのときは、ページ送りが出ない" do
      salmon = create(:bento, name: "鮭弁当")
      (1..20).each do |day|
        create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, day))
      end
      log_in_as_admin
      click_link "日別献立", exact: true

      expect(page).to have_text "2026年12月1日（火）"
      expect(page).to have_no_text "ページ"
    end
  end
end

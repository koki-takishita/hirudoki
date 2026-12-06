require "rails_helper"

RSpec.describe "弁当の管理" do
  # ログインのあとに出るのは注文の一覧なので、サイドバーから弁当の一覧を開く
  def log_in_as_admin_and_open_bentos
    log_in_as_admin
    click_link "弁当", exact: true
    expect(page).to have_css "h1", exact_text: "弁当"
  end

  context "ログインしていないとき" do
    it "弁当の一覧を開けず、ログインの画面に移る" do
      visit admin_bentos_path

      expect(page).to have_current_path new_admin_session_path
      expect(page).to have_text "ログインしてください"
    end

    it "弁当の登録の画面を開けず、ログインの画面に移る" do
      visit new_admin_bento_path

      expect(page).to have_current_path new_admin_session_path
      expect(page).to have_text "ログインしてください"
    end
  end

  context "ログインしているとき" do
    it "弁当が1件もないと、一覧に「弁当はまだ登録されていません」と出る" do
      log_in_as_admin_and_open_bentos

      expect(page).to have_css "h1", text: "弁当"
      expect(page).to have_text "弁当はまだ登録されていません"
    end

    it "弁当を登録すると、一覧にその弁当が販売中として出る" do
      log_in_as_admin_and_open_bentos
      click_link "＋ 弁当を登録する", exact: true

      expect(page).to have_css "h1", text: "弁当の登録"

      fill_in "弁当名", with: "鮭の塩焼き弁当"
      fill_in "説明", with: "脂ののった銀鮭を塩焼きにしました。"
      select "和食", from: "弁当タイプ"
      fill_in "価格（税抜・円）", with: "600"
      fill_in "表示順", with: "10"
      click_button "保存する"

      expect(page).to have_text "弁当を登録しました"
      within "tr", text: "鮭の塩焼き弁当" do
        expect(page).to have_text "和食"
        expect(page).to have_text "¥600"
        expect(page).to have_text "販売中"
      end
    end

    it "何も入れずに保存すると、項目ごとに理由が出て、登録されない" do
      log_in_as_admin_and_open_bentos
      click_link "＋ 弁当を登録する", exact: true

      expect(page).to have_css "h1", text: "弁当の登録"

      click_button "保存する"

      expect(page).to have_text "入力内容を確認してください（4件）"
      expect(page).to have_text "弁当名を入力してください"
      expect(page).to have_text "弁当タイプを選択してください"
      expect(page).to have_text "価格を入力してください"
      expect(page).to have_text "表示順を入力してください"

      visit admin_bentos_path

      expect(page).to have_text "弁当はまだ登録されていません"
    end

    it "入力エラーのとき、入力した値が残る" do
      log_in_as_admin_and_open_bentos
      click_link "＋ 弁当を登録する", exact: true

      expect(page).to have_css "h1", text: "弁当の登録"

      fill_in "弁当名", with: "鮭の塩焼き弁当"
      select "和食", from: "弁当タイプ"
      fill_in "価格（税抜・円）", with: "-1"
      fill_in "表示順", with: "10"
      choose "販売しない"
      click_button "保存する"

      expect(page).to have_text "入力内容を確認してください（1件）"
      expect(page).to have_text "価格は0以上の値にしてください"
      expect(page).to have_field "弁当名", with: "鮭の塩焼き弁当"
      expect(page).to have_select "弁当タイプ", selected: "和食"
      expect(page).to have_field "価格（税抜・円）", with: "-1"
      # ラジオボタンは見えなくして、ラベルをボタンの形にしているので、見えない欄も探す
      expect(page).to have_checked_field "販売しない", visible: :all
    end

    it "価格と表示順に全角の数字や文字を打っても、半角の数字として登録される" do
      log_in_as_admin_and_open_bentos
      click_link "＋ 弁当を登録する", exact: true
      expect(page).to have_css "h1", text: "弁当の登録"
      fill_in "弁当名", with: "鮭の塩焼き弁当"
      select "和食", from: "弁当タイプ"
      fill_in "価格（税抜・円）", with: "６００円"
      fill_in "表示順", with: " １０ "
      click_button "保存する"

      expect(page).to have_text "弁当を登録しました"
      expect(page).to have_css "td", exact_text: "¥600"
      expect(page).to have_css "td", exact_text: "10"
    end

    it "登録した内容が、編集の画面に入っている" do
      log_in_as_admin_and_open_bentos
      click_link "＋ 弁当を登録する", exact: true
      expect(page).to have_css "h1", text: "弁当の登録"
      fill_in "弁当名", with: "鮭の塩焼き弁当"
      fill_in "説明", with: "脂ののった銀鮭を塩焼きにしました。"
      select "洋食", from: "弁当タイプ"
      fill_in "価格（税抜・円）", with: "600"
      fill_in "表示順", with: "10"
      click_button "保存する"
      expect(page).to have_text "弁当を登録しました"
      click_link "鮭の塩焼き弁当を編集", exact: true

      expect(page).to have_css "h1", text: "弁当の編集"
      expect(page).to have_field "説明", with: "脂ののった銀鮭を塩焼きにしました。"
      expect(page).to have_select "弁当タイプ", selected: "洋食"
      expect(page).to have_field "表示順", with: "10"
    end

    it "編集で「販売しない」に切り替えると、一覧で非販売になる" do
      create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese", price: 600, position: 10)
      log_in_as_admin_and_open_bentos
      click_link "鮭の塩焼き弁当を編集", exact: true

      expect(page).to have_css "h1", text: "弁当の編集"
      expect(page).to have_field "弁当名", with: "鮭の塩焼き弁当"
      expect(page).to have_checked_field "販売する", visible: :all

      choose "販売しない"
      click_button "保存する"

      expect(page).to have_text "弁当を更新しました"
      within "tr", text: "鮭の塩焼き弁当" do
        expect(page).to have_text "非販売"
      end
    end

    it "編集で入力エラーになると、理由が出て、弁当は元のまま" do
      create(:bento, name: "鮭の塩焼き弁当", price: 600)
      log_in_as_admin_and_open_bentos
      click_link "鮭の塩焼き弁当を編集", exact: true

      expect(page).to have_css "h1", text: "弁当の編集"

      fill_in "価格（税抜・円）", with: "100000"
      click_button "保存する"

      expect(page).to have_text "価格は99999以下の値にしてください"

      visit admin_bentos_path

      within "tr", text: "鮭の塩焼き弁当" do
        expect(page).to have_text "¥600"
      end
    end

    it "削除を押して確認ダイアログで OK すると、一覧から消える" do
      create(:bento, name: "鮭の塩焼き弁当")
      log_in_as_admin_and_open_bentos

      expect(page).to have_css "td", text: "鮭の塩焼き弁当"

      accept_confirm "「鮭の塩焼き弁当」を削除します。よろしいですか？" do
        click_button "鮭の塩焼き弁当を削除"
      end

      expect(page).to have_text "弁当を削除しました"
      expect(page).to have_text "弁当はまだ登録されていません"
    end

    it "日別献立がある弁当は削除されず、理由と代わりの手段が出る" do
      bento = create(:bento, name: "鮭の塩焼き弁当")
      create(:daily_menu, bento: bento)
      log_in_as_admin_and_open_bentos

      expect(page).to have_css "td", text: "鮭の塩焼き弁当"

      accept_confirm "「鮭の塩焼き弁当」を削除します。よろしいですか？" do
        click_button "鮭の塩焼き弁当を削除"
      end

      expect(page).to have_text "この弁当の日別献立があるため、削除できません。販売をやめる場合は、「販売しない」に切り替えてください"
      expect(page).to have_css "td", text: "鮭の塩焼き弁当"
    end

    it "一覧は表示順の小さい順に並ぶ" do
      create(:bento, name: "中華弁当", bento_type: "chinese", position: 30)
      create(:bento, name: "鮭弁当", bento_type: "japanese", position: 10)
      create(:bento, name: "ハンバーグ弁当", bento_type: "western", position: 20)
      log_in_as_admin_and_open_bentos

      expect(page).to have_text(/鮭弁当.*ハンバーグ弁当.*中華弁当/m)
    end

    it "表示順が同じ弁当は、登録の古い順に並ぶ" do
      salmon = create(:bento, name: "鮭弁当", position: 10)
      create(:bento, name: "唐揚げ弁当", position: 10)
      # 更新を挟まないと、並び順に id を指定しなくても登録の順に返ってきて、違いを確かめられない
      salmon.update!(for_sale: false)
      log_in_as_admin_and_open_bentos

      expect(page).to have_text(/鮭弁当.*唐揚げ弁当/m)
    end

    it "21件あると、1ページ目に20件が出て、「次へ」で残りの1件が出る" do
      # 表示順の小さい順に並ぶので、01 番が先頭、21 番が最後
      (1..21).each do |number|
        create(:bento, name: format("日替わり弁当%02d", number), position: number)
      end
      log_in_as_admin_and_open_bentos
      expect(page).to have_text "1 / 2 ページ"
      expect(page).to have_text "日替わり弁当20"
      expect(page).to have_no_text "日替わり弁当21"
      click_link "次へ ›", exact: true

      expect(page).to have_text "2 / 2 ページ"
      expect(page).to have_text "日替わり弁当21"
      expect(page).to have_no_text "日替わり弁当20"
    end

    it "20件ちょうどのときは、ページ送りが出ない" do
      (1..20).each do |number|
        create(:bento, name: format("日替わり弁当%02d", number), position: number)
      end
      log_in_as_admin_and_open_bentos

      expect(page).to have_text "日替わり弁当20"
      expect(page).to have_no_text "ページ"
    end

    it "画像を選んで登録すると、一覧と編集の画面にその画像が出る" do
      log_in_as_admin_and_open_bentos
      click_link "＋ 弁当を登録する", exact: true
      expect(page).to have_css "h1", text: "弁当の登録"
      fill_in "弁当名", with: "鮭の塩焼き弁当"
      select "和食", from: "弁当タイプ"
      fill_in "価格（税抜・円）", with: "600"
      fill_in "表示順", with: "10"
      attach_file "画像（1枚）", file_fixture("bento.jpg")
      click_button "保存する"

      expect(page).to have_text "弁当を登録しました"
      expect(page).to have_css "img[alt='鮭の塩焼き弁当の画像'][src$='bento.jpg']"
      click_link "鮭の塩焼き弁当を編集", exact: true
      expect(page).to have_css "h1", text: "弁当の編集"
      expect(page).to have_css "img[alt='鮭の塩焼き弁当の画像'][src$='bento.jpg']"
    end

    it "編集で画像を差し替えると、新しい画像が出る" do
      bento = create(:bento, name: "鮭の塩焼き弁当")
      bento.image.attach(io: file_fixture("bento.jpg").open, filename: "bento.jpg")
      log_in_as_admin_and_open_bentos
      click_link "鮭の塩焼き弁当を編集", exact: true
      expect(page).to have_css "h1", text: "弁当の編集"
      attach_file "画像（1枚）", file_fixture("bento.png")
      click_button "保存する"

      expect(page).to have_text "弁当を更新しました"
      expect(page).to have_css "img[src$='bento.png']"
      expect(page).to have_no_css "img[src$='bento.jpg']"
    end

    it "画像のある弁当を、画像を選ばずに編集して保存すると、画像は元のまま" do
      bento = create(:bento, name: "鮭の塩焼き弁当")
      bento.image.attach(io: file_fixture("bento.jpg").open, filename: "bento.jpg")
      log_in_as_admin_and_open_bentos
      click_link "鮭の塩焼き弁当を編集", exact: true
      expect(page).to have_css "h1", text: "弁当の編集"
      choose "販売しない"
      click_button "保存する"

      expect(page).to have_text "弁当を更新しました"
      expect(page).to have_css "td", exact_text: "非販売"
      expect(page).to have_css "img[src$='bento.jpg']"
    end

    it "編集で画像でないファイルを選んで保存すると、理由が出て、画像は元のまま" do
      bento = create(:bento, name: "鮭の塩焼き弁当")
      bento.image.attach(io: file_fixture("bento.jpg").open, filename: "bento.jpg")
      log_in_as_admin_and_open_bentos
      click_link "鮭の塩焼き弁当を編集", exact: true
      expect(page).to have_css "h1", text: "弁当の編集"
      attach_file "画像（1枚）", file_fixture("menu.pdf")
      click_button "保存する"

      expect(page).to have_text "画像は JPEG・PNG・WebP のファイルを選んでください"
      expect(page).to have_css "img[src$='bento.jpg']"

      visit admin_bentos_path

      expect(page).to have_css "img[src$='bento.jpg']"
    end

    it "画像のある弁当が2件あると、一覧にそれぞれの画像が出る" do
      salmon = create(:bento, name: "鮭の塩焼き弁当", position: 10)
      salmon.image.attach(io: file_fixture("bento.jpg").open, filename: "bento.jpg")
      karaage = create(:bento, name: "唐揚げ弁当", position: 20)
      karaage.image.attach(io: file_fixture("bento.png").open, filename: "bento.png")
      log_in_as_admin_and_open_bentos

      expect(page).to have_css "img[alt='鮭の塩焼き弁当の画像'][src$='bento.jpg']"
      expect(page).to have_css "img[alt='唐揚げ弁当の画像'][src$='bento.png']"
    end

    it "画像のない弁当は、一覧に「画像なし」と出る" do
      create(:bento, name: "鮭の塩焼き弁当")
      log_in_as_admin_and_open_bentos

      expect(page).to have_css "td", exact_text: "画像なし"
    end

    it "価格は、3桁ごとにカンマで区切って出る" do
      create(:bento, name: "うな重弁当", price: 1200)
      log_in_as_admin_and_open_bentos

      expect(page).to have_css "td", exact_text: "¥1,200"
    end
  end
end

require "rails_helper"

RSpec.describe "配達エリアの管理" do
  context "ログインしていないとき" do
    it "配達エリアの一覧を開けず、ログインの画面に移る" do
      visit admin_delivery_areas_path

      expect(page).to have_current_path new_admin_session_path
      expect(page).to have_text "ログインしてください"
    end

    it "配達エリアの登録の画面を開けず、ログインの画面に移る" do
      visit new_admin_delivery_area_path

      expect(page).to have_current_path new_admin_session_path
      expect(page).to have_text "ログインしてください"
    end
  end

  context "ログインしているとき" do
    it "配達エリアが1件もないと、一覧に「配達エリアはまだ登録されていません」と出る" do
      log_in_as_admin
      click_link "配達エリア", exact: true

      expect(page).to have_css "h1", text: "配達エリア"
      expect(page).to have_text "配達エリアはまだ登録されていません"
    end

    it "配達エリアを登録すると、一覧にその配達エリアが有効として出る" do
      log_in_as_admin
      click_link "配達エリア", exact: true
      expect(page).to have_css "h1", text: "配達エリア"
      click_link "＋ 配達エリアを登録する", exact: true
      expect(page).to have_css "h1", text: "配達エリアの登録"
      fill_in "エリア名", with: "渋谷区神南一丁目"
      fill_in "郵便番号", with: "1500041"
      click_button "保存する"

      expect(page).to have_text "配達エリアを登録しました"
      expect(page).to have_css "td", exact_text: "渋谷区神南一丁目"
      expect(page).to have_css "td", exact_text: "150-0041"
      expect(page).to have_css "td", exact_text: "有効"
    end

    it "何も入れずに保存すると、項目ごとに理由が出て、登録されない" do
      log_in_as_admin
      click_link "配達エリア", exact: true
      expect(page).to have_css "h1", text: "配達エリア"
      click_link "＋ 配達エリアを登録する", exact: true
      expect(page).to have_css "h1", text: "配達エリアの登録"
      click_button "保存する"

      expect(page).to have_text "入力内容を確認してください（2件）"
      expect(page).to have_text "エリア名を入力してください"
      expect(page).to have_text "郵便番号を入力してください"
      expect(DeliveryArea.count).to eq 0
    end

    it "登録済みの郵便番号で登録しようとすると、理由が出て、入力した値が残る" do
      create(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500041")
      log_in_as_admin
      click_link "配達エリア", exact: true
      expect(page).to have_css "h1", text: "配達エリア"
      click_link "＋ 配達エリアを登録する", exact: true
      expect(page).to have_css "h1", text: "配達エリアの登録"
      fill_in "エリア名", with: "渋谷区神南二丁目"
      fill_in "郵便番号", with: "1500041"
      choose "無効"
      click_button "保存する"

      expect(page).to have_text "郵便番号はすでに登録されています"
      expect(page).to have_field "エリア名", with: "渋谷区神南二丁目"
      expect(page).to have_field "郵便番号", with: "1500041"
      expect(page).to have_checked_field "無効", visible: :all
    end

    it "ハイフン入りの郵便番号は、理由が出て登録されない" do
      log_in_as_admin
      click_link "配達エリア", exact: true
      expect(page).to have_css "h1", text: "配達エリア"
      click_link "＋ 配達エリアを登録する", exact: true
      expect(page).to have_css "h1", text: "配達エリアの登録"
      fill_in "エリア名", with: "渋谷区神南一丁目"
      fill_in "郵便番号", with: "150-0041"
      click_button "保存する"

      expect(page).to have_text "郵便番号は7桁の半角数字を、ハイフンなしで入力してください"
      expect(DeliveryArea.count).to eq 0
    end

    it "全角で打った郵便番号は、理由が出て登録されない" do
      log_in_as_admin
      click_link "配達エリア", exact: true
      expect(page).to have_css "h1", text: "配達エリア"
      click_link "＋ 配達エリアを登録する", exact: true
      expect(page).to have_css "h1", text: "配達エリアの登録"
      fill_in "エリア名", with: "渋谷区神南一丁目"
      fill_in "郵便番号", with: "１５０００４１"
      click_button "保存する"

      expect(page).to have_text "郵便番号は7桁の半角数字を、ハイフンなしで入力してください"
      expect(page).to have_field "郵便番号", with: "１５０００４１"
      expect(DeliveryArea.count).to eq 0
    end

    it "登録した内容が、編集の画面に入っている" do
      create(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500041", active: false)
      log_in_as_admin
      click_link "配達エリア", exact: true
      expect(page).to have_css "h1", text: "配達エリア"
      click_link "渋谷区神南一丁目を編集", exact: true

      expect(page).to have_css "h1", text: "配達エリアの編集"
      expect(page).to have_field "エリア名", with: "渋谷区神南一丁目"
      expect(page).to have_field "郵便番号", with: "1500041"
      expect(page).to have_checked_field "無効", visible: :all
    end

    it "編集で「無効」に切り替えると、一覧で無効になる" do
      create(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500041")
      log_in_as_admin
      click_link "配達エリア", exact: true
      expect(page).to have_css "h1", text: "配達エリア"
      click_link "渋谷区神南一丁目を編集", exact: true
      expect(page).to have_css "h1", text: "配達エリアの編集"
      choose "無効"
      click_button "保存する"

      expect(page).to have_text "配達エリアを更新しました"
      expect(page).to have_css "td", exact_text: "無効"
    end

    it "編集で入力エラーになると、理由が出て、配達エリアは元のまま" do
      delivery_area = create(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500041")
      log_in_as_admin
      click_link "配達エリア", exact: true
      expect(page).to have_css "h1", text: "配達エリア"
      click_link "渋谷区神南一丁目を編集", exact: true
      expect(page).to have_css "h1", text: "配達エリアの編集"
      fill_in "郵便番号", with: "150004"
      click_button "保存する"

      expect(page).to have_text "郵便番号は7桁の半角数字を、ハイフンなしで入力してください"
      expect(delivery_area.reload.postal_code).to eq "1500041"
    end

    it "削除を押して確認ダイアログで OK すると、一覧から消える" do
      create(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500041")
      log_in_as_admin
      click_link "配達エリア", exact: true
      expect(page).to have_css "h1", text: "配達エリア"
      accept_confirm "「渋谷区神南一丁目」を削除します。よろしいですか？" do
        click_button "渋谷区神南一丁目を削除"
      end

      expect(page).to have_text "配達エリアを削除しました"
      expect(page).to have_text "配達エリアはまだ登録されていません"
    end

    it "注文で指定されている配達エリアは削除されず、理由と代わりの手段が出る" do
      delivery_area = create(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500041")
      create(:order, delivery_area: delivery_area)
      log_in_as_admin
      click_link "配達エリア", exact: true
      expect(page).to have_css "h1", text: "配達エリア"
      accept_confirm "「渋谷区神南一丁目」を削除します。よろしいですか？" do
        click_button "渋谷区神南一丁目を削除"
      end

      expect(page).to have_text "この配達エリアを指定した注文または定期注文設定があるため、削除できません。配達をやめる場合は、無効に切り替えてください"
      expect(page).to have_css "td", exact_text: "渋谷区神南一丁目"
    end

    it "一覧は郵便番号の小さい順に並ぶ" do
      create(:delivery_area, name: "渋谷区道玄坂二丁目", postal_code: "1500043")
      create(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500041")
      create(:delivery_area, name: "渋谷区宇田川町", postal_code: "1500042")
      log_in_as_admin
      click_link "配達エリア", exact: true

      expect(page).to have_text(/渋谷区神南一丁目.*渋谷区宇田川町.*渋谷区道玄坂二丁目/m)
    end

    it "21件あると、1ページ目に20件が出て、「次へ」で残りの1件が出る" do
      # 郵便番号の小さい順に並ぶので、01 番が先頭、21 番が最後
      (1..21).each do |number|
        create(:delivery_area, name: format("配達エリア%02d", number), postal_code: format("15000%02d", number))
      end
      log_in_as_admin
      click_link "配達エリア", exact: true
      expect(page).to have_text "1 / 2 ページ"
      expect(page).to have_text "配達エリア20"
      expect(page).to have_no_text "配達エリア21"
      click_link "次へ ›", exact: true

      expect(page).to have_text "2 / 2 ページ"
      expect(page).to have_text "配達エリア21"
      expect(page).to have_no_text "配達エリア20"
    end

    it "20件ちょうどのときは、ページ送りが出ない" do
      (1..20).each do |number|
        create(:delivery_area, name: format("配達エリア%02d", number), postal_code: format("15000%02d", number))
      end
      log_in_as_admin
      click_link "配達エリア", exact: true

      expect(page).to have_text "配達エリア20"
      expect(page).to have_no_text "ページ"
    end
  end
end

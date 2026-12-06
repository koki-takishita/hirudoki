require "rails_helper"

RSpec.describe "献立一覧" do
  describe "2026/12/03（木）9:00 に、12/3 の献立が2件（鮭は残り 12 個、ハンバーグは売り切れ）あるとき" do
    before do
      travel_to Time.zone.local(2026, 12, 3, 9, 0, 0)
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese", price: 600, position: 10)
      salmon.image.attach(io: file_fixture("bento.jpg").open, filename: "bento.jpg")
      hamburg = create(:bento, name: "デミグラスハンバーグ弁当", bento_type: "western", price: 680, position: 20)
      # 並び（弁当の表示順の小さい順）を確かめるので、表示順の大きいハンバーグの献立を先に登録する
      hamburg_menu = create(:daily_menu, bento: hamburg, served_on: Date.new(2026, 12, 3), capacity: 3)
      salmon_menu = create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 3), capacity: 20)
      # 鮭：上限 20 −（注文済 3 ＋ 注文済 3 ＋ 受取済 2）＝ 残り 12。キャンセル済みの 3個は数えない
      create(:order, daily_menu: salmon_menu, quantity: 3)
      create(:order, daily_menu: salmon_menu, quantity: 3)
      create(:order, daily_menu: salmon_menu, quantity: 2, status: "received")
      create(:order, daily_menu: salmon_menu, quantity: 3, status: "canceled")
      # ハンバーグ：上限 3 − 注文済 3 ＝ 残り 0
      create(:order, daily_menu: hamburg_menu, quantity: 3)
    end

    it "ログインせずに開くと、先頭の日（当日）の献立が、弁当の表示順に出る" do
      visit root_path

      expect(page).to have_css "h1", text: "2026年12月3日（木）の献立"
      expect(page).to have_select "提供日", selected: "2026年12月3日（木）"
      expect(page).to have_select "弁当タイプ", selected: "すべて", options: %w[すべて 和食 洋食 中華 ヘルシー]
      expect(page).to have_text "注文・変更は当日 10:00 まで"
      expect(all("li h2").map(&:text)).to eq %w[鮭の塩焼き弁当 デミグラスハンバーグ弁当]
    end

    it "献立には、弁当タイプ・価格・画像・残数が出る。残数が 0 の献立は「売り切れ」、画像の無い弁当は「画像なし」と出る" do
      visit root_path

      within "li", text: "鮭の塩焼き弁当" do
        expect(page).to have_text "和食"
        expect(page).to have_text "¥600 税抜"
        expect(page).to have_text "残り 12 個"
        expect(page).to have_css "img[alt='鮭の塩焼き弁当の画像']"
      end
      within "li", text: "デミグラスハンバーグ弁当" do
        expect(page).to have_text "洋食"
        expect(page).to have_text "¥680 税抜"
        expect(page).to have_text "売り切れ（残り 0 個）"
        expect(page).to have_text "画像なし"
      end
    end

    it "弁当タイプ「洋食」で絞り込むと、洋食の献立だけが出て、選んだ値がセレクトに残る" do
      visit root_path
      select "洋食", from: "弁当タイプ"
      click_button "絞り込む"

      expect(page).to have_select "弁当タイプ", selected: "洋食"
      expect(page).to have_select "提供日", selected: "2026年12月3日（木）"
      expect(page).to have_text "デミグラスハンバーグ弁当"
      expect(page).to have_no_text "鮭の塩焼き弁当"
    end

    it "献立の無い提供日（12/5）で絞り込むと、「条件に合う献立はありません」と出る" do
      visit root_path
      select "2026年12月5日（土）", from: "提供日"
      click_button "絞り込む"

      expect(page).to have_css "h1", text: "2026年12月5日（土）の献立"
      expect(page).to have_select "提供日", selected: "2026年12月5日（土）"
      expect(page).to have_text "条件に合う献立はありません"
      expect(page).to have_no_text "鮭の塩焼き弁当"
    end

    it "選択肢に無い提供日（15日先）と弁当タイプを URL で送ると、先頭の日の「すべて」の献立が出る" do
      visit root_path(served_on: "2026-12-18", bento_type: "italian")

      expect(page).to have_css "h1", text: "2026年12月3日（木）の献立"
      expect(page).to have_select "提供日", selected: "2026年12月3日（木）"
      expect(page).to have_select "弁当タイプ", selected: "すべて"
      expect(page).to have_text "鮭の塩焼き弁当"
      expect(page).to have_text "デミグラスハンバーグ弁当"
    end

    it "日付として読めない提供日を URL で送っても、エラーの画面にせず、先頭の日の献立が出る" do
      visit root_path(served_on: "きのう")

      expect(page).to have_css "h1", text: "2026年12月3日（木）の献立"
      expect(page).to have_text "鮭の塩焼き弁当"
    end
  end

  it "提供日の選択肢は、当日〜14日先の15日（10:00:00 ちょうどは、まだ当日を選べる）" do
    travel_to Time.zone.local(2026, 12, 3, 10, 0, 0) do
      visit root_path

      expect(page).to have_css "h1", text: "2026年12月3日（木）の献立"
      options = find_field("提供日").all("option").map(&:text)
      expect(options.size).to eq 15
      expect(options.first).to eq "2026年12月3日（木）"
      expect(options.last).to eq "2026年12月17日（木）"
    end
  end

  it "当日の 10:00:01 を過ぎると、当日は選択肢から外れ、翌日の献立が出る" do
    create(:daily_menu, served_on: Date.new(2026, 12, 3), bento: create(:bento, name: "鮭の塩焼き弁当"))
    create(:daily_menu, served_on: Date.new(2026, 12, 4), bento: create(:bento, name: "油淋鶏と焼売の中華弁当"))

    travel_to Time.zone.local(2026, 12, 3, 10, 0, 1) do
      visit root_path

      expect(page).to have_css "h1", text: "2026年12月4日（金）の献立"
      options = find_field("提供日").all("option").map(&:text)
      expect(options.first).to eq "2026年12月4日（金）"
      expect(options).not_to include "2026年12月3日（木）"
      expect(page).to have_text "油淋鶏と焼売の中華弁当"
      expect(page).to have_no_text "鮭の塩焼き弁当"
    end
  end

  it "非販売の弁当の献立は出ない（販売中の弁当の献立は出る）" do
    salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese")
    hamburg = create(:bento, name: "デミグラスハンバーグ弁当", bento_type: "western", for_sale: false)
    create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 3))
    create(:daily_menu, bento: hamburg, served_on: Date.new(2026, 12, 3))

    travel_to Time.zone.local(2026, 12, 3, 9, 0, 0) do
      visit root_path

      expect(page).to have_text "鮭の塩焼き弁当"
      expect(page).to have_no_text "デミグラスハンバーグ弁当"
    end
  end
end

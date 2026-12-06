require "rails_helper"

RSpec.describe "評価の投稿" do
  describe "2026/12/03（木）12:00 に、12/1 の「鮭の塩焼き弁当」の受取済の注文があるとき" do
    before do
      travel_to Time.zone.local(2026, 12, 3, 12, 0, 0)
      user = log_in_as_user
      bento = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese", price: 600)
      past_menu = create(:daily_menu, bento: bento, served_on: Date.new(2026, 12, 1))
      # 献立の詳細を開けるのは、当日（締切の前）〜14日先の献立だけ。評価は弁当ごとに集めるので、同じ弁当の 12/4 の献立で確かめる
      create(:daily_menu, bento: bento, served_on: Date.new(2026, 12, 4))
      create(:order, user: user, daily_menu: past_menu, status: "received")
    end

    # before で作った、ログインした利用者の注文
    def own_order
      User.find_by!(email: "taro@example.com").orders.sole
    end

    it "受取済の注文の詳細に「評価する」が出て、押すと評価の投稿に移る。評価は、どれも選ばれていない" do
      visit order_path(own_order)

      expect(page).to have_text "ステータス\n受取済"
      expect(page).to have_no_text "あなたの評価"

      click_link "評価する", exact: true

      expect(page).to have_css "h1", text: "評価の投稿"
      expect(page).to have_title "評価の投稿 | ひるどき"
      expect(page).to have_current_path new_order_review_path(own_order)
      expect(page).to have_text "鮭の塩焼き弁当\n2026年12月1日（火）"
      expect(page).to have_no_checked_field visible: :all
      expect(page).to have_text "評価は1回だけ投稿できます。投稿したあとは、変更・削除できません"
    end

    it "評価の投稿のタブバーは「マイページ」だけが現在地になる" do
      visit new_order_review_path(own_order)

      expect(page).to have_css "h1", text: "評価の投稿"
      expect(page).to have_css "a[aria-current='page']", text: "マイページ"
      expect(page).to have_css "a[aria-current='page']", count: 1
    end

    it "評価（4）とコメントを入れて投稿すると、注文詳細に評価が出て、「評価する」が消える" do
      visit order_path(own_order)
      click_link "評価する", exact: true
      expect(page).to have_css "h1", text: "評価の投稿"
      choose "★★★★☆ 4"
      fill_in "コメント（任意）", with: "鮭が大きくて満足でした。"
      click_button "評価を投稿する"

      expect(page).to have_text "評価を投稿しました"
      expect(page).to have_current_path order_path(own_order)
      within "section", text: "あなたの評価" do
        expect(page).to have_text "★★★★☆\n鮭が大きくて満足でした。"
      end
      expect(page).to have_no_link "評価する"
      expect(own_order.review).to have_attributes(rating: 4, comment: "鮭が大きくて満足でした。")
    end

    it "投稿した評価は、その弁当の献立の詳細の、平均評価と評価の一覧に出る" do
      visit new_order_review_path(own_order)
      choose "★★★★☆ 4"
      fill_in "コメント（任意）", with: "鮭が大きくて満足でした。"
      click_button "評価を投稿する"
      expect(page).to have_text "評価を投稿しました"

      visit daily_menu_path(DailyMenu.find_by!(served_on: Date.new(2026, 12, 4)))

      expect(page).to have_css "h1", text: "鮭の塩焼き弁当"
      expect(page).to have_text "★★★★☆ 4.0（1件）"
      within "section", text: "みんなの評価（1件）" do
        expect(all("li").map(&:text)).to eq ["★★★★☆\n鮭が大きくて満足でした。"]
      end
    end

    it "コメントの改行は、注文詳細でも、献立の詳細の評価の一覧でも、改行して出る" do
      create(:review, order: own_order, rating: 4, comment: "鮭が大きくて満足でした。\nまた頼みます。")
      visit order_path(own_order)

      expect(page).to have_css "section", text: "あなたの評価\n★★★★☆\n鮭が大きくて満足でした。\nまた頼みます。", exact_text: true

      visit daily_menu_path(DailyMenu.find_by!(served_on: Date.new(2026, 12, 4)))

      within "section", text: "みんなの評価（1件）" do
        expect(all("li").map(&:text)).to eq ["★★★★☆\n鮭が大きくて満足でした。\nまた頼みます。"]
      end
    end

    it "コメントを入れずに、評価（5）だけで投稿できる" do
      visit new_order_review_path(own_order)
      choose "★★★★★ 5"
      click_button "評価を投稿する"

      expect(page).to have_text "評価を投稿しました"
      # コメントが無いときは、星だけが出る
      expect(page).to have_css "section", text: "あなたの評価\n★★★★★", exact_text: true
      expect(own_order.review).to have_attributes(rating: 5, comment: "")
    end

    it "評価を選ばずに投稿すると、理由が評価の下に出て、コメントは残り、評価は保存されない" do
      visit new_order_review_path(own_order)
      fill_in "コメント（任意）", with: "鮭が大きくて満足でした。"
      click_button "評価を投稿する"

      expect(page).to have_text "入力内容を確認してください（1件）"
      within "fieldset", text: "評価" do
        expect(page).to have_text "評価を選択してください"
      end
      expect(page).to have_css "h1", text: "評価の投稿"
      expect(page).to have_field "コメント（任意）", with: "鮭が大きくて満足でした。"
      expect(Review.count).to eq 0
    end

    it "コメントが 1,001文字だと、理由がコメントの下に出て、選んだ評価（3）は残り、評価は保存されない" do
      visit new_order_review_path(own_order)
      choose "★★★☆☆ 3"
      fill_in "コメント（任意）", with: "あ" * 1_001
      click_button "評価を投稿する"

      expect(page).to have_text "入力内容を確認してください（1件）"
      expect(page).to have_css "h1", text: "評価の投稿"
      expect(find_field("コメント（任意）").ancestor(".field")).to have_text "コメントは1000文字以内で入力してください"
      expect(page).to have_checked_field "★★★☆☆ 3", visible: :all
      expect(Review.count).to eq 0
    end

    it "理由が出たあとに、評価を選んで投稿し直せる" do
      visit new_order_review_path(own_order)
      click_button "評価を投稿する"
      expect(page).to have_text "評価を選択してください"
      choose "★★★☆☆ 3"
      click_button "評価を投稿する"

      expect(page).to have_text "評価を投稿しました"
      expect(own_order.review.rating).to eq 3
    end

    it "「‹ 注文詳細へ」を押すと、注文詳細に戻る" do
      visit new_order_review_path(own_order)
      click_link "‹ 注文詳細へ", exact: true

      expect(page).to have_css "h1", text: "注文詳細"
      expect(page).to have_current_path order_path(own_order)
    end

    it "評価済みの注文の評価の投稿の URL を開くと、注文詳細に移り、評価できないと出る" do
      create(:review, order: own_order, rating: 5)
      visit new_order_review_path(own_order)

      expect(page).to have_css "h1", text: "注文詳細"
      expect(page).to have_current_path order_path(own_order)
      expect(page).to have_css "[role='alert']", text: "この注文は、評価できません"
    end

    # 2つのタブで評価の投稿を開き、両方から投稿したとき
    it "評価の投稿を開いたあとに評価済みになった注文は、投稿すると、注文詳細に移り、評価できないと出て、先の評価が残る" do
      visit new_order_review_path(own_order)
      choose "★☆☆☆☆ 1"
      create(:review, order: own_order, rating: 5)
      click_button "評価を投稿する"

      expect(page).to have_css "h1", text: "注文詳細"
      expect(page).to have_css "[role='alert']", text: "この注文は、評価できません"
      expect(page).to have_css "section", text: "あなたの評価\n★★★★★", exact_text: true
      expect(Review.pluck(:rating)).to eq [5]
    end

    it "評価の投稿を開いたあとに、管理者がキャンセル済に変えた注文は、投稿すると、注文詳細に移り、評価できないと出る" do
      visit new_order_review_path(own_order)
      choose "★★★★☆ 4"
      own_order.update!(status: "canceled")
      click_button "評価を投稿する"

      expect(page).to have_css "h1", text: "注文詳細"
      expect(page).to have_css "[role='alert']", text: "この注文は、評価できません"
      expect(Review.count).to eq 0
    end

    it "評価したあとにキャンセル済になった注文の詳細にも、評価が出る（「評価する」は出ない）" do
      create(:review, order: own_order, rating: 2, comment: "ご飯が少なめでした。")
      own_order.update!(status: "canceled")
      visit order_path(own_order)

      expect(page).to have_text "ステータス\nキャンセル済"
      within "section", text: "あなたの評価" do
        expect(page).to have_text "★★☆☆☆\nご飯が少なめでした。"
      end
      expect(page).to have_no_link "評価する"
    end

    # テスト環境は、404 の画面の代わりに例外の詳しい画面を出す（404 の画面そのものは error_pages_spec で確かめる）
    it "ほかの利用者の注文の評価の投稿の URL は、404 になる（自分の注文は開ける）" do
      others_order = create(:order, user: create(:user, email: "hanako@example.com"), status: "received")
      visit new_order_review_path(others_order)

      expect(page).to have_text "ActiveRecord::RecordNotFound"
      expect(page).to have_no_css "h1", text: "評価の投稿"

      visit new_order_review_path(own_order)

      expect(page).to have_css "h1", text: "評価の投稿"
    end

    # 画面を開けるのは自分の注文だけなので、開いたあとに注文の持ち主を変えて、他人の注文への送信にする
    it "ほかの利用者の注文への評価の投稿は、404 になり、評価は保存されない" do
      visit new_order_review_path(own_order)
      choose "★★★★☆ 4"
      Order.sole.update!(user: create(:user, email: "hanako@example.com"))
      click_button "評価を投稿する"

      expect(page).to have_text "ActiveRecord::RecordNotFound"
      expect(Review.count).to eq 0
    end
  end

  describe "注文済の注文" do
    it "注文詳細に「評価する」が出ない。評価の投稿の URL を開くと、注文詳細に移り、評価できないと出る" do
      travel_to Time.zone.local(2026, 12, 3, 9, 0, 0)
      user = log_in_as_user
      order = create(:order, user: user, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))
      visit order_path(order)

      expect(page).to have_text "ステータス\n注文済"
      expect(page).to have_no_link "評価する"

      visit new_order_review_path(order)

      expect(page).to have_css "h1", text: "注文詳細"
      expect(page).to have_current_path order_path(order)
      expect(page).to have_css "[role='alert']", text: "この注文は、評価できません"
    end
  end

  it "ログインせずに評価の投稿の URL を開くと、ログインの画面に移る" do
    order = create(:order, status: "received")
    visit new_order_review_path(order)

    expect(page).to have_css "h1", text: "ログイン"
    expect(page).to have_current_path new_session_path
  end
end

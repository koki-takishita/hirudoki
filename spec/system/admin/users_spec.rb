require "rails_helper"

RSpec.describe "利用者の一覧・詳細" do
  context "ログインしていないとき" do
    it "利用者の一覧を開けず、ログインの画面に移る" do
      visit admin_users_path

      expect(page).to have_current_path new_admin_session_path
      expect(page).to have_text "ログインしてください"
    end

    it "利用者の詳細を開けず、ログインの画面に移る" do
      user = create(:user, name: "山田 太郎")

      visit admin_user_path(user)

      expect(page).to have_current_path new_admin_session_path
      expect(page).to have_text "ログインしてください"
      expect(page).to have_no_text "山田 太郎"
    end
  end

  context "管理者ではなく、利用者としてログインしているとき" do
    it "利用者の一覧を開けず、管理者ログインの画面に移る" do
      log_in_as_user

      visit admin_users_path

      expect(page).to have_current_path new_admin_session_path
      expect(page).to have_text "ログインしてください"
      expect(page).to have_no_text "taro@example.com"
    end
  end

  context "ログインしているとき" do
    it "利用者が1人もいないと、一覧に「利用者はまだ登録されていません」と出る" do
      log_in_as_admin
      click_link "利用者", exact: true

      expect(page).to have_css "h1", text: "利用者"
      expect(page).to have_text "利用者はまだ登録されていません"
    end

    it "一覧に、利用者が登録日の新しい順に、氏名・メールアドレス・電話番号・登録日つきで出る" do
      create(:user, name: "山田 太郎", email: "taro@example.com", phone_number: "09012345678",
                    created_at: Time.zone.local(2026, 11, 20, 12, 0))
      create(:user, name: "森 千尋", email: "chihiro@example.com", phone_number: "09088990011",
                    created_at: Time.zone.local(2026, 12, 4, 12, 0))
      create(:user, name: "佐藤 花子", email: "hanako@example.com", phone_number: "08098765432",
                    created_at: Time.zone.local(2026, 11, 21, 12, 0))
      log_in_as_admin
      click_link "利用者", exact: true

      expect(page).to have_css "h1", text: "利用者"
      expect(page).to have_text(/森 千尋.*佐藤 花子.*山田 太郎/m)
      within "tr", text: "山田 太郎" do
        expect(page).to have_css "td", exact_text: "taro@example.com"
        expect(page).to have_css "td", exact_text: "09012345678"
        expect(page).to have_css "td", exact_text: "2026年11月20日"
      end
    end

    it "同じ日時に登録された利用者は、あとから登録されたほうが上に出る" do
      create(:user, name: "先に登録した人", created_at: Time.zone.local(2026, 12, 1, 9, 0))
      create(:user, name: "あとから登録した人", created_at: Time.zone.local(2026, 12, 1, 9, 0))
      log_in_as_admin
      click_link "利用者", exact: true

      expect(page).to have_css "h1", text: "利用者"
      expect(page).to have_text(/あとから登録した人.*先に登録した人/m)
    end

    it "登録日は、一覧でも詳細でも、日本時間の日付で、月と日を 0 で埋めずに出る" do
      # 日本時間の 2027/1/1 8:59 は、UTC では 2026/12/31 23:59
      create(:user, name: "山田 太郎", created_at: Time.zone.local(2027, 1, 1, 8, 59))
      log_in_as_admin
      click_link "利用者", exact: true

      expect(page).to have_css "h1", text: "利用者"
      expect(page).to have_css "td", exact_text: "2027年1月1日"

      click_link "山田 太郎", exact: true

      expect(page).to have_css "h1", text: "山田 太郎"
      expect(page).to have_css "dd", exact_text: "2027年1月1日"
    end

    it "一覧の氏名を押すと、その利用者の登録情報が出て、一覧へ戻れる" do
      create(:user, name: "佐藤 花子", email: "hanako@example.com", phone_number: "08098765432",
                    created_at: Time.zone.local(2026, 11, 21, 12, 0))
      create(:user, name: "山田 太郎", email: "taro@example.com", phone_number: "09012345678",
                    created_at: Time.zone.local(2026, 11, 20, 12, 0))
      log_in_as_admin
      click_link "利用者", exact: true
      expect(page).to have_css "h1", text: "利用者"
      click_link "山田 太郎", exact: true

      expect(page).to have_css "h1", text: "山田 太郎"
      expect(page).to have_css "dd", exact_text: "taro@example.com"
      expect(page).to have_css "dd", exact_text: "09012345678"
      expect(page).to have_css "dd", exact_text: "2026年11月20日"
      expect(page).to have_no_text "hanako@example.com"

      click_link "‹ 利用者の一覧へ", exact: true

      expect(page).to have_css "h1", exact_text: "利用者"
      expect(page).to have_text "佐藤 花子"
    end
  end
end

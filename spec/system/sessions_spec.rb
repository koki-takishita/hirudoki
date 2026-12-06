require "rails_helper"

RSpec.describe "利用者のログイン" do
  it "ログインしていなくても献立の画面を開け、ヘッダーの「ログイン」からログインの画面に移る" do
    visit root_path

    expect(page).to have_css "h1", text: "献立"

    click_link "ログイン", exact: true

    expect(page).to have_css "h1", text: "ログイン"
    expect(page).to have_current_path new_session_path
  end

  it "パスワードが違うとログインできず、どちらが違うかは出さない" do
    create(:user, email: "taro@example.com", password: "user-password1")
    visit new_session_path
    fill_in "メールアドレス", with: "taro@example.com"
    fill_in "パスワード", with: "wrong-password"
    click_button "ログインする"

    expect(page).to have_text "メールアドレスかパスワードが違います"
    expect(page).to have_field "メールアドレス", with: "taro@example.com"
    expect(page).to have_field "パスワード", with: ""
  end

  it "登録のないメールアドレスでも、パスワードが違うときと同じメッセージを出す" do
    create(:user, email: "taro@example.com", password: "user-password1")
    visit new_session_path
    fill_in "メールアドレス", with: "nobody@example.com"
    fill_in "パスワード", with: "user-password1"
    click_button "ログインする"

    expect(page).to have_text "メールアドレスかパスワードが違います"
  end

  it "パスワードを送らないリクエストでも、エラーの画面にせず、ログインの失敗として扱う" do
    create(:user, email: "taro@example.com", password: "user-password1")
    visit new_session_path
    fill_in "メールアドレス", with: "taro@example.com"
    # 無効（disabled）にした欄の値は、フォームを送るときに送られない
    page.execute_script("arguments[0].disabled = true", find_field("パスワード"))
    click_button "ログインする"

    expect(page).to have_text "メールアドレスかパスワードが違います"
  end

  it "ログインすると献立の画面に移り、ログアウトするとログインの画面に戻る" do
    create(:user, email: "taro@example.com", password: "user-password1")
    visit new_session_path
    fill_in "メールアドレス", with: "taro@example.com"
    fill_in "パスワード", with: "user-password1"
    click_button "ログインする"

    expect(page).to have_text "ログインしました"
    expect(page).to have_css "h1", text: "献立"
    expect(page).to have_button "ログアウト"
    expect(page).to have_no_link "ログイン"

    click_button "ログアウト"

    expect(page).to have_text "ログアウトしました"
    expect(page).to have_current_path new_session_path
    expect(page).to have_link "ログイン"
  end

  describe "管理者のログインとの関係" do
    it "利用者としてログインしても、管理画面は開けず、管理者ログインの画面に移る" do
      log_in_as_user
      visit admin_root_path

      expect(page).to have_current_path new_admin_session_path
      expect(page).to have_text "ログインしてください"
    end

    it "利用者としてログイン中に管理者としてログインしても、利用者のログインは外れない" do
      log_in_as_user
      log_in_as_admin
      visit root_path

      expect(page).to have_css "h1", text: "献立"
      expect(page).to have_button "ログアウト"
    end

    it "管理者としてログイン中に利用者としてログインしても、管理者のログインは外れない" do
      log_in_as_admin
      log_in_as_user
      visit admin_root_path

      expect(page).to have_css "h1", exact_text: "注文"
    end

    it "管理者がログアウトしても、利用者のログインは外れない" do
      log_in_as_user
      log_in_as_admin
      click_button "ログアウト"

      expect(page).to have_text "ログアウトしました"

      visit root_path

      expect(page).to have_css "h1", text: "献立"
      expect(page).to have_button "ログアウト"
    end

    it "利用者がログアウトしても、管理画面を開ける" do
      log_in_as_admin
      log_in_as_user
      click_button "ログアウト"

      expect(page).to have_text "ログアウトしました"

      visit admin_root_path

      expect(page).to have_css "h1", exact_text: "注文"
    end
  end
end

module AdminLogin
  def log_in_as_admin
    create(:admin, email: "admin@example.com", password: "admin-password")
    visit new_admin_session_path
    fill_in "メールアドレス", with: "admin@example.com"
    fill_in "パスワード", with: "admin-password"
    click_button "ログインする"
    # 画面が変わる前に次の操作を始めると、ログインの画面のリンクやボタンを探してしまう
    expect(page).to have_text "ログインしました"
  end
end

RSpec.configure do |config|
  config.include AdminLogin, type: :system
end

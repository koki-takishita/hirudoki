module UserLogin
  def log_in_as_user
    user = create(:user, email: "taro@example.com", password: "user-password1")
    visit new_session_path
    fill_in "メールアドレス", with: "taro@example.com"
    fill_in "パスワード", with: "user-password1"
    click_button "ログインする"
    # 画面が変わる前に次の操作を始めると、ログインの画面のリンクやボタンを探してしまう
    expect(page).to have_text "ログインしました"
    user
  end
end

RSpec.configure do |config|
  config.include UserLogin, type: :system
end

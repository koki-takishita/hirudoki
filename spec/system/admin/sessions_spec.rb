require "rails_helper"

RSpec.describe "管理者のログイン" do
  before do
    create(:admin, name: "山本 管理", email: "admin@example.com", password: "admin-password")
  end

  it "ログインしていないと管理画面を開けず、ログインの画面に移る" do
    visit admin_root_path

    expect(page).to have_current_path new_admin_session_path
    expect(page).to have_text "ログインしてください"
    expect(page).to have_button "ログインする"
  end

  it "パスワードが違うとログインできず、どちらが違うかは出さない" do
    visit new_admin_session_path
    fill_in "メールアドレス", with: "admin@example.com"
    fill_in "パスワード", with: "wrong-password"
    click_button "ログインする"

    expect(page).to have_text "メールアドレスかパスワードが違います"
    expect(page).to have_field "メールアドレス", with: "admin@example.com"
    expect(page).to have_field "パスワード", with: ""
  end

  it "登録のないメールアドレスでも、パスワードが違うときと同じメッセージを出す" do
    visit new_admin_session_path
    fill_in "メールアドレス", with: "nobody@example.com"
    fill_in "パスワード", with: "admin-password"
    click_button "ログインする"

    expect(page).to have_text "メールアドレスかパスワードが違います"
  end

  it "パスワードを送らないリクエストでも、エラーの画面にせず、ログインの失敗として扱う" do
    visit new_admin_session_path
    fill_in "メールアドレス", with: "admin@example.com"
    # 無効（disabled）にした欄の値は、フォームを送るときに送られない
    page.execute_script("arguments[0].disabled = true", find_field("パスワード"))
    click_button "ログインする"

    expect(page).to have_text "メールアドレスかパスワードが違います"
  end

  it "目のボタンを押すと入力したパスワードが見え、もう一度押すと隠れる" do
    visit new_admin_session_path
    fill_in "パスワード", with: "admin-password"
    click_button "パスワードを表示する"

    expect(page).to have_field "パスワード", type: "text", with: "admin-password"

    click_button "パスワードを表示する"

    expect(page).to have_field "パスワード", type: "password", with: "admin-password"
  end

  it "ログインすると弁当の一覧に移り、ログアウトするとログインの画面に戻る" do
    visit new_admin_session_path
    fill_in "メールアドレス", with: "admin@example.com"
    fill_in "パスワード", with: "admin-password"
    click_button "ログインする"

    expect(page).to have_text "ログインしました"
    expect(page).to have_css "h1", text: "弁当"

    click_button "ログアウト"

    expect(page).to have_text "ログアウトしました"
    expect(page).to have_current_path new_admin_session_path
  end

  it "ログアウトしたあとは、管理画面を開けない" do
    visit new_admin_session_path
    fill_in "メールアドレス", with: "admin@example.com"
    fill_in "パスワード", with: "admin-password"
    click_button "ログインする"

    expect(page).to have_text "ログインしました"

    click_button "ログアウト"

    expect(page).to have_text "ログアウトしました"

    visit admin_root_path

    expect(page).to have_current_path new_admin_session_path
    expect(page).to have_text "ログインしてください"
  end
end

require "rails_helper"

RSpec.describe "ユーザー情報の編集" do
  describe "ログインしていないとき" do
    it "編集画面は開けず、ログインの画面に移る。ログインすると編集画面に戻る" do
      create(:user, email: "taro@example.com", password: "user-password1")
      visit edit_user_path

      expect(page).to have_text "ログインしてください"
      expect(page).to have_current_path new_session_path

      fill_in "メールアドレス", with: "taro@example.com"
      fill_in "パスワード", with: "user-password1"
      click_button "ログインする"

      expect(page).to have_css "h1", text: "ユーザー情報の編集"
    end

    it "編集画面を開いたあとにログインが切れてから更新すると、ログインの画面に移り、保存されない" do
      user = log_in_as_user
      visit edit_user_path
      fill_in "氏名", with: "山田 次郎"
      page.driver.browser.manage.delete_all_cookies
      click_button "更新する"

      expect(page).to have_text "ログインしてください"
      expect(page).to have_current_path new_session_path
      expect(user.reload.name).to eq "山田 太郎"
    end
  end

  it "マイページの「編集する」から編集画面に移り、今の氏名と電話番号が入っている（メールアドレスとパスワードの欄は無い）" do
    log_in_as_user
    visit mypage_path
    click_link "編集する"

    expect(page).to have_css "h1", text: "ユーザー情報の編集"
    expect(page).to have_current_path edit_user_path
    expect(page).to have_field "氏名", with: "山田 太郎"
    expect(page).to have_field "電話番号", with: "09012345678"
    expect(page).to have_no_field "メールアドレス"
    expect(page).to have_no_field "パスワード"
    expect(page).to have_css "a[aria-current='page']", text: "マイページ"
    expect(page).to have_css "a[aria-current='page']", count: 1
  end

  it "氏名と電話番号を変えて更新すると、マイページに戻り、メッセージと新しい値が出る" do
    user = log_in_as_user
    visit edit_user_path
    fill_in "氏名", with: "山田 次郎"
    fill_in "電話番号", with: "08099998888"
    click_button "更新する"

    expect(page).to have_text "ユーザー情報の更新に成功しました"
    expect(page).to have_current_path mypage_path
    expect(find("dt", text: "氏名").sibling("dd")).to have_text "山田 次郎", exact: true
    expect(find("dt", text: "電話番号").sibling("dd")).to have_text "08099998888", exact: true
    expect(user.reload).to have_attributes(name: "山田 次郎", phone_number: "08099998888")
  end

  it "空の氏名とハイフン入りの電話番号では更新できず、項目ごとに理由が出て、入力した値が残る" do
    user = log_in_as_user
    visit edit_user_path
    fill_in "氏名", with: ""
    fill_in "電話番号", with: "090-1234-5678"
    click_button "更新する"

    expect(page).to have_text "入力内容を確認してください（2件）"
    expect(page).to have_text "氏名を入力してください"
    expect(page).to have_text "電話番号は10桁か11桁の半角数字を、ハイフンなしで入力してください"
    expect(page).to have_field "電話番号", with: "090-1234-5678"
    expect(page).to have_css "a[aria-current='page']", text: "マイページ"
    expect(user.reload).to have_attributes(name: "山田 太郎", phone_number: "09012345678")
  end

  it "フォームにメールアドレスとパスワードを足して送っても、その2つは変わらない（氏名は変わる）" do
    user = log_in_as_user
    visit edit_user_path
    page.execute_script(<<~JS)
      const form = document.querySelector("form[action='/user']")
      form.insertAdjacentHTML("beforeend", `
        <input type="hidden" name="user[email]" value="hacked@example.com">
        <input type="hidden" name="user[password]" value="hacked-password1">
      `)
    JS
    fill_in "氏名", with: "山田 次郎"
    click_button "更新する"

    expect(page).to have_text "ユーザー情報の更新に成功しました"
    user.reload
    expect(user.name).to eq "山田 次郎"
    expect(user.email).to eq "taro@example.com"
    expect(user.authenticate("user-password1")).to be_truthy
  end
end

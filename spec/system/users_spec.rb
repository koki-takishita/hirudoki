require "rails_helper"

RSpec.describe "利用者登録" do
  it "献立の画面のヘッダーの「新規登録」から、利用者登録の画面に移る" do
    visit root_path

    expect(page).to have_css "h1", text: "献立"

    click_link "新規登録", exact: true

    expect(page).to have_css "h1", text: "新規登録"
    expect(page).to have_current_path new_user_path
  end

  it "何も入れずに登録すると、項目ごとに理由が出て、登録されない" do
    visit new_user_path
    click_button "登録する"

    expect(page).to have_text "入力内容を確認してください（4件）"
    expect(page).to have_text "氏名を入力してください"
    expect(page).to have_text "メールアドレスを入力してください"
    expect(page).to have_text "パスワードを入力してください"
    expect(page).to have_text "電話番号を入力してください"
    expect(User.count).to eq 0
  end

  it "パスワードを送らないリクエストでも、エラーの画面にせず、入力エラーとして扱う" do
    visit new_user_path
    fill_in "氏名", with: "山田 太郎"
    fill_in "メールアドレス", with: "taro@example.com"
    fill_in "電話番号", with: "09012345678"
    # 無効（disabled）にした欄の値は、フォームを送るときに送られない
    page.execute_script("arguments[0].disabled = true", find_field("パスワード"))
    click_button "登録する"

    expect(page).to have_text "パスワードを入力してください"
    expect(User.count).to eq 0
  end

  it "英字だけのパスワードでは登録できず、数字も要ると出る" do
    visit new_user_path
    fill_in "氏名", with: "山田 太郎"
    fill_in "メールアドレス", with: "taro@example.com"
    fill_in "パスワード", with: "only-letters"
    fill_in "電話番号", with: "09012345678"
    click_button "登録する"

    expect(page).to have_text "パスワードは英字と数字を両方含めてください"
    expect(User.count).to eq 0
  end

  it "空白だけのパスワードでは登録できず、使える文字が出る" do
    visit new_user_path
    fill_in "氏名", with: "山田 太郎"
    fill_in "メールアドレス", with: "taro@example.com"
    fill_in "パスワード", with: "        "
    fill_in "電話番号", with: "09012345678"
    click_button "登録する"

    expect(page).to have_text "パスワードは半角の英数字と記号で入力してください"
    expect(User.count).to eq 0
  end

  it "登録済みのメールアドレスと9桁の電話番号では登録できず、パスワードのほかは入力した値が残る" do
    create(:user, email: "taro@example.com")
    visit new_user_path
    fill_in "氏名", with: "山田 太郎"
    fill_in "メールアドレス", with: "taro@example.com"
    fill_in "パスワード", with: "taro-password1"
    fill_in "電話番号", with: "03-1234-567"
    click_button "登録する"

    expect(page).to have_text "入力内容を確認してください（2件）"
    expect(page).to have_text "メールアドレスはすでに登録されています"
    expect(page).to have_text "電話番号は10桁か11桁の半角数字で入力してください。半角のハイフンは、あってもなくても入力できます"
    expect(page).to have_field "氏名", with: "山田 太郎"
    expect(page).to have_field "メールアドレス", with: "taro@example.com"
    expect(page).to have_field "電話番号", with: "03-1234-567"
    expect(page).to have_field "パスワード", with: ""
    # 先に登録してあった1人のまま
    expect(User.count).to eq 1
  end

  it "ハイフン入りの電話番号でも登録でき、ハイフンなしで保存される" do
    visit new_user_path
    fill_in "氏名", with: "山田 太郎"
    fill_in "メールアドレス", with: "taro@example.com"
    fill_in "パスワード", with: "taro-password1"
    fill_in "電話番号", with: "090-1234-5678"
    click_button "登録する"

    expect(page).to have_text "利用者登録が完了しました"
    expect(page).to have_css "h1", text: "献立"
    expect(User.find_by!(email: "taro@example.com").phone_number).to eq "09012345678"
  end

  it "登録すると、ログインした状態で献立の画面に移る" do
    visit new_user_path
    fill_in "氏名", with: "山田 太郎"
    fill_in "メールアドレス", with: "taro@example.com"
    fill_in "パスワード", with: "taro-password1"
    fill_in "電話番号", with: "09012345678"
    click_button "登録する"

    expect(page).to have_text "利用者登録が完了しました"
    expect(page).to have_css "h1", text: "献立"
    expect(page).to have_current_path root_path
    expect(page).to have_button "ログアウト"
  end

  it "注文の入力を開こうとしてログインの画面に移り、そこから登録すると、献立の画面ではなく注文の入力に戻る" do
    daily_menu = create(:daily_menu, bento: create(:bento, name: "鮭の塩焼き弁当"))
    visit new_daily_menu_order_path(daily_menu)

    expect(page).to have_css "h1", text: "ログイン"

    within("main") { click_link "新規登録", exact: true }

    expect(page).to have_css "h1", text: "新規登録"

    fill_in "氏名", with: "山田 太郎"
    fill_in "メールアドレス", with: "taro@example.com"
    fill_in "パスワード", with: "taro-password1"
    fill_in "電話番号", with: "09012345678"
    click_button "登録する"

    expect(page).to have_text "利用者登録が完了しました"
    expect(page).to have_css "h1", text: "注文の入力"
    expect(page).to have_text "鮭の塩焼き弁当"
    expect(page).to have_current_path new_daily_menu_order_path(daily_menu)
  end

  it "登録してログアウトしたあと、登録したメールアドレスとパスワードでログインできる" do
    visit new_user_path
    fill_in "氏名", with: "山田 太郎"
    fill_in "メールアドレス", with: "taro@example.com"
    fill_in "パスワード", with: "taro-password1"
    fill_in "電話番号", with: "09012345678"
    click_button "登録する"

    expect(page).to have_text "利用者登録が完了しました"

    click_button "ログアウト"

    expect(page).to have_text "ログアウトしました"
    expect(page).to have_current_path new_session_path

    fill_in "メールアドレス", with: "taro@example.com"
    fill_in "パスワード", with: "taro-password1"
    click_button "ログインする"

    expect(page).to have_text "ログインしました"
    expect(page).to have_css "h1", text: "献立"
  end

  it "目のボタンを押すと入力したパスワードが見え、もう一度押すと隠れる" do
    visit new_user_path
    fill_in "パスワード", with: "taro-password1"
    click_button "パスワードを表示する"

    expect(page).to have_field "パスワード", type: "text", with: "taro-password1"

    click_button "パスワードを表示する"

    expect(page).to have_field "パスワード", type: "password", with: "taro-password1"
  end

  it "ログインの画面と利用者登録の画面を、フォームの下のリンクで行き来できる" do
    visit new_session_path
    within "main" do
      click_link "新規登録", exact: true
    end

    expect(page).to have_css "h1", text: "新規登録"

    within "main" do
      click_link "ログイン", exact: true
    end

    expect(page).to have_css "h1", text: "ログイン"
    expect(page).to have_current_path new_session_path
  end
end

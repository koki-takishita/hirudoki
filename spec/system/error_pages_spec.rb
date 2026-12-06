require "rails_helper"

# エラー画面は public/ の静的な HTML。テスト環境は例外の詳しい画面を出す設定なので、ファイルを直接開いて確かめる
RSpec.describe "エラー画面" do
  it "404 の画面に「ページが見つかりません」と、トップへ戻るリンクが出る" do
    visit "/404.html"

    expect(page).to have_title "ページが見つかりません | ひるどき"
    expect(page).to have_css "h1", text: "ページが見つかりません"
    expect(page).to have_link "トップへ戻る", href: "/"
  end
end

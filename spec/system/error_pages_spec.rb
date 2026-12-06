require "rails_helper"

# エラー画面は public/ の静的な HTML。テスト環境は例外の詳しい画面を出す設定なので、ファイルを直接開いて確かめる
RSpec.describe "エラー画面" do
  it "404 の画面に「ページが見つかりません」と、トップへ戻るリンクが出る" do
    visit "/404.html"

    expect(page).to have_title "ページが見つかりません | ひるどき"
    expect(page).to have_css "h1", text: "ページが見つかりません"
    expect(page).to have_link "トップへ戻る", href: "/"
  end

  it "422 の画面に「操作を完了できませんでした」と、トップへ戻るリンクが出る" do
    visit "/422.html"

    expect(page).to have_title "操作を完了できませんでした | ひるどき"
    expect(page).to have_css "h1", text: "操作を完了できませんでした"
    expect(page).to have_link "トップへ戻る", href: "/"
  end

  it "500 の画面に「エラーが発生しました」と、トップへ戻るリンクが出る" do
    visit "/500.html"

    expect(page).to have_title "エラーが発生しました | ひるどき"
    expect(page).to have_css "h1", text: "エラーが発生しました"
    expect(page).to have_link "トップへ戻る", href: "/"
  end
end

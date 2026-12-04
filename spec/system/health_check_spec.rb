require "rails_helper"

# 稼働の確認に使うページ（/up）が開けること。system spec の土台（ブラウザの起動から後片付けまで）が動くことも、ここで分かる
RSpec.describe "ヘルスチェック" do
  it "/up を開くと、動いていることを示す緑の画面が出る" do
    visit "/up"

    expect(page).to have_css "body[style='background-color: green']"
  end
end

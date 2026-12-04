require "rails_helper"

# 画面をまだ作っていないうちから、system spec がブラウザの起動から後片付けまで動くことを確かめるために置く
RSpec.describe "ヘルスチェック" do
  it "/up を開くと、動いていることを示す緑の画面が出る" do
    visit "/up"

    expect(page).to have_css "body[style='background-color: green']"
  end
end

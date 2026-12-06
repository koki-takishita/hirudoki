require "rails_helper"

RSpec.describe Order do
  describe "関連" do
    it "利用者・日別献立・配達エリアに属する" do
      user = create(:user, name: "山田 太郎")
      daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 7))
      delivery_area = create(:delivery_area, name: "渋谷区神南一丁目")
      order = create(:order, user: user, daily_menu: daily_menu, delivery_area: delivery_area)

      expect(order.user.name).to eq "山田 太郎"
      expect(order.daily_menu.served_on).to eq Date.new(2026, 12, 7)
      expect(order.delivery_area.name).to eq "渋谷区神南一丁目"
    end

    it "手動注文は、生成元の定期注文設定を持たない" do
      order = create(:order, subscription: nil)

      expect(order.reload.subscription).to be_nil
    end

    it "評価を1件持つ" do
      order = create(:order, status: "received")
      review = create(:review, order: order)

      expect(order.review).to eq review
    end
  end

  # あとでモデルに検証を足しても DB の制約を確かめられるように、検証を通さずに保存する（save!(validate: false)）
  describe "DB の制約" do
    it "ステータスは、指定しなければ注文済（ordered）になる" do
      order = create(:order)

      expect(order.reload.status).to eq "ordered"
    end

    it "ステータスが3つ以外だと保存できない" do
      order = build(:order, status: "shipped")

      expect { order.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid)
    end

    it "個数が 3、ステータスがキャンセル済（canceled）なら保存できる" do
      order = build(:order, quantity: 3, status: "canceled")

      order.save!(validate: false)

      expect(order.reload).to have_attributes(quantity: 3, status: "canceled")
    end

    it "個数が 0 だと保存できない" do
      order = build(:order, quantity: 0)

      expect { order.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid)
    end

    it "個数が 4 だと保存できない" do
      order = build(:order, quantity: 4)

      expect { order.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid)
    end
  end
end

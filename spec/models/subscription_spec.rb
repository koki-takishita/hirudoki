require "rails_helper"

RSpec.describe Subscription do
  describe "関連" do
    it "利用者と配達エリアに属し、生成した注文を持つ" do
      user = create(:user, name: "山田 太郎")
      delivery_area = create(:delivery_area, name: "渋谷区神南一丁目")
      subscription = create(:subscription, user: user, delivery_area: delivery_area)
      order = create(:order, user: user, subscription: subscription)

      expect(subscription.user.name).to eq "山田 太郎"
      expect(subscription.delivery_area.name).to eq "渋谷区神南一丁目"
      expect(subscription.orders).to eq [order]
    end
  end

  # あとでモデルに検証を足しても DB の制約を確かめられるように、検証を通さずに保存する（save!(validate: false)）
  describe "DB の制約" do
    it "有効フラグは、指定しなければ true になる" do
      subscription = create(:subscription)

      expect(subscription.reload.active).to be true
    end

    it "同じ利用者・同じ曜日の定期注文設定は保存できない" do
      user = create(:user)
      create(:subscription, user: user, day_of_week: 1)
      duplicate = build(:subscription, user: user, day_of_week: 1)

      expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "曜日が金曜（5）、個数が 3 なら保存できる" do
      subscription = build(:subscription, day_of_week: 5, quantity: 3)

      subscription.save!(validate: false)

      expect(subscription.reload).to have_attributes(day_of_week: 5, quantity: 3)
    end

    it "曜日が日曜（0）だと保存できない" do
      subscription = build(:subscription, day_of_week: 0)

      expect { subscription.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid)
    end

    it "曜日が土曜（6）だと保存できない" do
      subscription = build(:subscription, day_of_week: 6)

      expect { subscription.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid)
    end

    it "弁当タイプが4つ以外だと保存できない" do
      subscription = build(:subscription, bento_type: "italian")

      expect { subscription.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid)
    end

    it "個数が 0 だと保存できない" do
      subscription = build(:subscription, quantity: 0)

      expect { subscription.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid)
    end

    it "個数が 4 だと保存できない" do
      subscription = build(:subscription, quantity: 4)

      expect { subscription.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid)
    end
  end
end

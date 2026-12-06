require "rails_helper"

RSpec.describe User do
  describe "関連" do
    it "注文と定期注文設定を持つ" do
      user = create(:user)
      order = create(:order, user: user)
      subscription = create(:subscription, user: user)

      expect(user.orders).to eq [order]
      expect(user.subscriptions).to eq [subscription]
    end
  end

  describe "DB の制約" do
    it "同じメールアドレスの利用者は保存できない" do
      create(:user, email: "taro@example.com")

      expect { create(:user, email: "taro@example.com") }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end
end

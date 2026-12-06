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

  # あとでモデルに検証を足しても DB の制約を確かめられるように、検証を通さずに保存する（save!(validate: false)）
  describe "DB の制約" do
    it "同じメールアドレスの利用者は保存できない" do
      create(:user, email: "taro@example.com")
      duplicate = build(:user, email: "taro@example.com")

      expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  describe "メールアドレス" do
    it "前後の空白を取り、小文字にそろえて保存する" do
      user = create(:user, email: " Taro@Example.com ")

      expect(user.email).to eq "taro@example.com"
    end
  end

  describe ".authenticate_by" do
    it "メールアドレスの大文字と小文字が違っても、その利用者を返す" do
      user = create(:user, email: "taro@example.com", password: "user-password")

      expect(described_class.authenticate_by(email: "Taro@Example.com", password: "user-password")).to eq user
    end
  end
end

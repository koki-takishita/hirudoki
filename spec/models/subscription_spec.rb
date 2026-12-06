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

  # モデルの検証を通さずに保存して、DB の制約だけを確かめる（save!(validate: false)）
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

  describe "曜日" do
    it "月曜（1）と金曜（5）は保存できる" do
      expect(build(:subscription, day_of_week: 1)).to be_valid
      expect(build(:subscription, day_of_week: 5)).to be_valid
    end

    it "空だと保存できない" do
      subscription = build(:subscription, day_of_week: nil)

      expect(subscription).not_to be_valid
      expect(subscription.errors.full_messages).to eq ["曜日は月曜日から金曜日の中から選んでください"]
    end

    it "日曜（0）は保存できない" do
      expect(build(:subscription, day_of_week: 0)).not_to be_valid
    end

    it "土曜（6）は保存できない" do
      expect(build(:subscription, day_of_week: 6)).not_to be_valid
    end

    it "同じ利用者が同じ曜日に2件目を登録しようとすると、保存できず、理由が入る" do
      user = create(:user)
      create(:subscription, user: user, day_of_week: 1)
      duplicate = build(:subscription, user: user, day_of_week: 1)

      expect(duplicate).not_to be_valid
      expect(duplicate.errors.full_messages).to eq ["この曜日の定期注文は、すでに設定されています"]
    end

    it "同じ利用者でも、別の曜日なら保存できる" do
      user = create(:user)
      create(:subscription, user: user, day_of_week: 1)

      expect(build(:subscription, user: user, day_of_week: 2)).to be_valid
    end

    it "別の利用者なら、同じ曜日でも保存できる" do
      create(:subscription, user: create(:user), day_of_week: 1)

      expect(build(:subscription, user: create(:user), day_of_week: 1)).to be_valid
    end
  end

  describe "弁当タイプ" do
    it "空だと保存できない" do
      subscription = build(:subscription, bento_type: nil)

      expect(subscription).not_to be_valid
      expect(subscription.errors.full_messages).to eq ["弁当タイプを選択してください"]
    end

    it "4つ以外の値は保存できない" do
      expect(build(:subscription, bento_type: "italian")).not_to be_valid
    end

    it "ヘルシー（healthy）は保存できる" do
      expect(build(:subscription, bento_type: "healthy")).to be_valid
    end
  end

  describe "個数" do
    it "1 と 3 は保存できる" do
      expect(build(:subscription, quantity: 1)).to be_valid
      expect(build(:subscription, quantity: 3)).to be_valid
    end

    it "空だと保存できない" do
      subscription = build(:subscription, quantity: nil)

      expect(subscription).not_to be_valid
      expect(subscription.errors.full_messages).to eq ["個数を選択してください"]
    end

    it "0 は保存できない" do
      expect(build(:subscription, quantity: 0)).not_to be_valid
    end

    it "4 は保存できない" do
      expect(build(:subscription, quantity: 4)).not_to be_valid
    end

    it "小数（1.5）は保存できない" do
      expect(build(:subscription, quantity: "1.5")).not_to be_valid
    end
  end

  describe "配達エリア" do
    it "空だと保存できない" do
      subscription = build(:subscription, delivery_area: nil)

      expect(subscription).not_to be_valid
      expect(subscription.errors.full_messages).to eq ["配達エリアを選択してください"]
    end

    it "無効な配達エリアは保存できず、理由が入る" do
      subscription = build(:subscription, delivery_area: create(:delivery_area, active: false))

      expect(subscription).not_to be_valid
      expect(subscription.errors.full_messages).to eq ["配達エリアは、現在配達できるエリアから選んでください"]
    end

    it "登録したあとで配達エリアが無効になった設定は、ほかの項目だけを変えても保存できない" do
      delivery_area = create(:delivery_area)
      subscription = create(:subscription, delivery_area: delivery_area)
      delivery_area.update!(active: false)

      expect(subscription.reload.update(active: false)).to be false
      expect(subscription.errors.full_messages).to eq ["配達エリアは、現在配達できるエリアから選んでください"]
    end
  end

  describe "配達先住所" do
    it "空だと保存できない" do
      subscription = build(:subscription, delivery_address: "")

      expect(subscription).not_to be_valid
      expect(subscription.errors.full_messages).to eq ["配達先住所を入力してください"]
    end

    it "255文字は保存できる" do
      expect(build(:subscription, delivery_address: "あ" * 255)).to be_valid
    end

    it "256文字は保存できない" do
      subscription = build(:subscription, delivery_address: "あ" * 256)

      expect(subscription).not_to be_valid
      expect(subscription.errors.full_messages).to eq ["配達先住所は255文字以内で入力してください"]
    end

    it "前後の空白は、取り除いて保存される" do
      subscription = create(:subscription, delivery_address: " 渋谷区神南1-2-3 ○○ビル 5F\n")

      expect(subscription.reload.delivery_address).to eq "渋谷区神南1-2-3 ○○ビル 5F"
    end

    it "前後の全角の空白も取り除き、途中の空白はそのまま残す" do
      subscription = create(:subscription, delivery_address: "　渋谷区神南1-2-3　○○ビル　5F　")

      expect(subscription.reload.delivery_address).to eq "渋谷区神南1-2-3　○○ビル　5F"
    end
  end

  describe "有効フラグ" do
    it "空だと保存できない" do
      subscription = build(:subscription, active: nil)

      expect(subscription).not_to be_valid
      expect(subscription.errors.full_messages).to eq ["定期注文の利用を選択してください"]
    end

    it "false（停止）は保存できる" do
      expect(build(:subscription, active: false)).to be_valid
    end
  end
end

require "rails_helper"

RSpec.describe DeliveryArea do
  describe "関連" do
    it "注文と定期注文設定を持つ" do
      delivery_area = create(:delivery_area)
      order = create(:order, delivery_area: delivery_area)
      subscription = create(:subscription, delivery_area: delivery_area)

      expect(delivery_area.orders).to eq [order]
      expect(delivery_area.subscriptions).to eq [subscription]
    end
  end

  # あとでモデルに検証を足しても DB の制約を確かめられるように、検証を通さずに保存する（save!(validate: false)）
  describe "DB の制約" do
    it "有効フラグは、指定しなければ true になる" do
      delivery_area = create(:delivery_area)

      expect(delivery_area.reload.active).to be true
    end

    it "同じ郵便番号の配達エリアは保存できない" do
      create(:delivery_area, postal_code: "1500041")

      duplicate = build(:delivery_area, postal_code: "1500041")

      expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "郵便番号がハイフン入りだと保存できない" do
      delivery_area = build(:delivery_area, postal_code: "150-0041")

      expect { delivery_area.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid)
    end

    it "郵便番号が6桁だと保存できない" do
      delivery_area = build(:delivery_area, postal_code: "150004")

      expect { delivery_area.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid)
    end

    it "郵便番号が8桁だと保存できない" do
      delivery_area = build(:delivery_area, postal_code: "15000411")

      expect { delivery_area.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid)
    end

    it "注文から参照されている配達エリアは、DB から消せない" do
      order = create(:order)

      expect { order.delivery_area.delete }.to raise_error(ActiveRecord::InvalidForeignKey)
    end
  end
end

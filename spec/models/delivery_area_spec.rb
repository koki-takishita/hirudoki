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

  describe "エリア名" do
    it "空だと保存できない" do
      delivery_area = build(:delivery_area, name: "")

      expect(delivery_area).not_to be_valid
      expect(delivery_area.errors.full_messages).to eq ["エリア名を入力してください"]
    end

    it "100文字は保存できる" do
      delivery_area = build(:delivery_area, name: "あ" * 100)

      expect(delivery_area).to be_valid
    end

    it "101文字は保存できない" do
      delivery_area = build(:delivery_area, name: "あ" * 101)

      expect(delivery_area).not_to be_valid
      expect(delivery_area.errors.full_messages).to eq ["エリア名は100文字以内で入力してください"]
    end

    it "ほかの配達エリアと同じ名前でも保存できる" do
      create(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500041")
      delivery_area = build(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500042")

      expect(delivery_area).to be_valid
    end
  end

  describe "郵便番号" do
    it "空だと保存できない" do
      delivery_area = build(:delivery_area, postal_code: "")

      expect(delivery_area).not_to be_valid
      expect(delivery_area.errors.full_messages).to eq ["郵便番号を入力してください"]
    end

    it "数字7桁は保存できる" do
      delivery_area = build(:delivery_area, postal_code: "1500041")

      expect(delivery_area).to be_valid
    end

    it "0 で始まる7桁は、先頭の 0 が残ったまま保存される" do
      delivery_area = create(:delivery_area, postal_code: "0600001")

      expect(delivery_area.reload.postal_code).to eq "0600001"
    end

    it "前後の半角の空白は、取り除いて保存される" do
      delivery_area = create(:delivery_area, postal_code: " 1500041 ")

      expect(delivery_area.reload.postal_code).to eq "1500041"
    end

    it "前後の全角の空白も、取り除いて保存される" do
      delivery_area = create(:delivery_area, postal_code: "　1500041　")

      expect(delivery_area.reload.postal_code).to eq "1500041"
    end

    it "途中に空白があると保存できない" do
      delivery_area = build(:delivery_area, postal_code: "150 0041")

      expect(delivery_area).not_to be_valid
      expect(delivery_area.errors.full_messages).to eq ["郵便番号は7桁の半角数字を、ハイフンなしで入力してください"]
    end

    it "全角の数字は保存できない" do
      delivery_area = build(:delivery_area, postal_code: "１５０００４１")

      expect(delivery_area).not_to be_valid
      expect(delivery_area.errors.full_messages).to eq ["郵便番号は7桁の半角数字を、ハイフンなしで入力してください"]
    end

    it "丸数字は保存できない" do
      delivery_area = build(:delivery_area, postal_code: "①②③④⑤⑥⑦")

      expect(delivery_area).not_to be_valid
      expect(delivery_area.errors.full_messages).to eq ["郵便番号は7桁の半角数字を、ハイフンなしで入力してください"]
    end

    it "6桁は保存できない" do
      delivery_area = build(:delivery_area, postal_code: "150004")

      expect(delivery_area).not_to be_valid
      expect(delivery_area.errors.full_messages).to eq ["郵便番号は7桁の半角数字を、ハイフンなしで入力してください"]
    end

    it "8桁は保存できない" do
      delivery_area = build(:delivery_area, postal_code: "15000411")

      expect(delivery_area).not_to be_valid
      expect(delivery_area.errors.full_messages).to eq ["郵便番号は7桁の半角数字を、ハイフンなしで入力してください"]
    end

    it "ハイフン入りは保存できない" do
      delivery_area = build(:delivery_area, postal_code: "150-0041")

      expect(delivery_area).not_to be_valid
      expect(delivery_area.errors.full_messages).to eq ["郵便番号は7桁の半角数字を、ハイフンなしで入力してください"]
    end

    it "数字でない文字は保存できない" do
      delivery_area = build(:delivery_area, postal_code: "abcdefg")

      expect(delivery_area).not_to be_valid
      expect(delivery_area.errors.full_messages).to eq ["郵便番号は7桁の半角数字を、ハイフンなしで入力してください"]
    end

    it "ほかの配達エリアと同じ郵便番号は保存できない" do
      create(:delivery_area, postal_code: "1500041")
      delivery_area = build(:delivery_area, postal_code: "1500041")

      expect(delivery_area).not_to be_valid
      expect(delivery_area.errors.full_messages).to eq ["郵便番号はすでに登録されています"]
    end
  end

  describe "有効フラグ" do
    it "空だと保存できない" do
      delivery_area = build(:delivery_area, active: nil)

      expect(delivery_area).not_to be_valid
      expect(delivery_area.errors.full_messages).to eq ["状態を選択してください"]
    end
  end

  describe "削除（課題の 3-7）" do
    it "注文から参照されていると削除できず、理由が入る" do
      delivery_area = create(:delivery_area)
      create(:order, delivery_area: delivery_area)

      expect(delivery_area.destroy).to be false
      expect(delivery_area.errors.full_messages).to eq ["この配達エリアを指定した注文または定期注文設定があるため、削除できません。配達をやめる場合は、無効に切り替えてください"]
      expect(described_class.count).to eq 1
    end

    it "キャンセル済みの注文だけから参照されていても、削除できない" do
      delivery_area = create(:delivery_area)
      create(:order, delivery_area: delivery_area, status: "canceled")

      expect(delivery_area.destroy).to be false
      expect(described_class.count).to eq 1
    end

    it "定期注文設定から参照されていると削除できず、理由が入る" do
      delivery_area = create(:delivery_area)
      create(:subscription, delivery_area: delivery_area)

      expect(delivery_area.destroy).to be false
      expect(delivery_area.errors.full_messages).to eq ["この配達エリアを指定した注文または定期注文設定があるため、削除できません。配達をやめる場合は、無効に切り替えてください"]
      expect(described_class.count).to eq 1
    end

    it "どこからも参照されていなければ削除できる" do
      delivery_area = create(:delivery_area)

      delivery_area.destroy

      expect(described_class.count).to eq 0
    end
  end
end

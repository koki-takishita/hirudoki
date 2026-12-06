require "rails_helper"

RSpec.describe DailyMenu do
  describe "関連" do
    it "弁当に属し、注文を持つ" do
      bento = create(:bento, name: "鮭の塩焼き弁当")
      daily_menu = create(:daily_menu, bento: bento)
      order = create(:order, daily_menu: daily_menu)

      expect(daily_menu.bento.name).to eq "鮭の塩焼き弁当"
      expect(bento.daily_menus).to eq [daily_menu]
      expect(daily_menu.orders).to eq [order]
    end
  end

  describe "必須の項目" do
    it "提供日・弁当・提供数上限があれば保存できる" do
      daily_menu = build(:daily_menu, served_on: Date.new(2026, 12, 8), bento: create(:bento), capacity: 20)

      expect(daily_menu).to be_valid
    end

    it "提供日が空だと保存できない" do
      daily_menu = build(:daily_menu, served_on: "")

      expect(daily_menu).not_to be_valid
      expect(daily_menu.errors.full_messages).to eq ["提供日を入力してください"]
    end

    it "弁当が空だと保存できない" do
      daily_menu = build(:daily_menu, bento: nil)

      expect(daily_menu).not_to be_valid
      expect(daily_menu.errors.full_messages).to eq ["弁当を選択してください"]
    end

    it "提供数上限が空だと保存できない" do
      daily_menu = build(:daily_menu, capacity: "")

      expect(daily_menu).not_to be_valid
      expect(daily_menu.errors.full_messages).to eq ["提供数上限を入力してください"]
    end
  end

  describe "提供日" do
    it "過去の提供日も保存できる" do
      travel_to Time.zone.local(2026, 12, 6, 12, 0) do
        daily_menu = build(:daily_menu, served_on: Date.new(2026, 12, 5))

        expect(daily_menu).to be_valid
      end
    end
  end

  describe "弁当" do
    it "非販売の弁当の献立を保存できる" do
      daily_menu = build(:daily_menu, bento: create(:bento, for_sale: false))

      expect(daily_menu).to be_valid
    end
  end

  describe "提供数上限" do
    it "0 と 9,999 は保存できる" do
      zero = build(:daily_menu, capacity: 0)
      largest = build(:daily_menu, capacity: 9_999)

      expect(zero).to be_valid
      expect(largest).to be_valid
    end

    it "-1 は保存できない" do
      daily_menu = build(:daily_menu, capacity: -1)

      expect(daily_menu).not_to be_valid
      expect(daily_menu.errors.full_messages).to eq ["提供数上限は0以上の値にしてください"]
    end

    it "10,000 は保存できない" do
      daily_menu = build(:daily_menu, capacity: 10_000)

      expect(daily_menu).not_to be_valid
      expect(daily_menu.errors.full_messages).to eq ["提供数上限は9999以下の値にしてください"]
    end

    it "小数は保存できない" do
      daily_menu = build(:daily_menu, capacity: "1.5")

      expect(daily_menu).not_to be_valid
      expect(daily_menu.errors.full_messages).to eq ["提供数上限は整数で入力してください"]
    end
  end

  describe "同じ提供日に、同じ弁当タイプの献立は1件まで" do
    it "同じ提供日に、同じ弁当タイプの別の弁当の献立は保存できない" do
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese")
      teriyaki = create(:bento, name: "鶏の照り焼き弁当", bento_type: "japanese")
      create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 8))

      daily_menu = build(:daily_menu, bento: teriyaki, served_on: Date.new(2026, 12, 8))

      expect(daily_menu).not_to be_valid
      expect(daily_menu.errors.full_messages).to eq ["弁当と同じ弁当タイプの献立が、この提供日にすでに登録されています"]
    end

    it "同じ提供日に、同じ弁当の献立は保存できない" do
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese")
      create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 8))

      daily_menu = build(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 8))

      expect(daily_menu).not_to be_valid
      expect(daily_menu.errors.full_messages).to eq ["弁当と同じ弁当タイプの献立が、この提供日にすでに登録されています"]
    end

    it "同じ提供日に、別の弁当タイプの献立は保存できる" do
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese")
      hamburg = create(:bento, name: "デミグラスハンバーグ弁当", bento_type: "western")
      create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 8))

      daily_menu = build(:daily_menu, bento: hamburg, served_on: Date.new(2026, 12, 8))

      expect(daily_menu).to be_valid
    end

    it "別の提供日なら、同じ弁当タイプの献立を保存できる" do
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese")
      teriyaki = create(:bento, name: "鶏の照り焼き弁当", bento_type: "japanese")
      create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 8))

      daily_menu = build(:daily_menu, bento: teriyaki, served_on: Date.new(2026, 12, 9))

      expect(daily_menu).to be_valid
    end

    it "保存済みの献立は、自分自身を重なりに数えない（提供数上限だけを変えて保存できる）" do
      daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 8), capacity: 20)

      daily_menu.capacity = 30

      expect(daily_menu).to be_valid
    end

    it "保存済みの献立の弁当を、同じ提供日にもうある弁当タイプの弁当に替えると保存できない" do
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese")
      teriyaki = create(:bento, name: "鶏の照り焼き弁当", bento_type: "japanese")
      hamburg = create(:bento, name: "デミグラスハンバーグ弁当", bento_type: "western")
      create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 8))
      daily_menu = create(:daily_menu, bento: hamburg, served_on: Date.new(2026, 12, 8))

      daily_menu.bento = teriyaki

      expect(daily_menu).not_to be_valid
      expect(daily_menu.errors.full_messages).to eq ["弁当と同じ弁当タイプの献立が、この提供日にすでに登録されています"]
    end
  end

  describe "削除" do
    it "注文がある日別献立は削除できない（キャンセル済みの注文でも）" do
      daily_menu = create(:daily_menu)
      create(:order, daily_menu: daily_menu, status: "canceled")

      expect(daily_menu.destroy).to be false
      expect(described_class.exists?(daily_menu.id)).to be true
      expect(daily_menu.errors.full_messages).to eq ["注文があるため、削除できません"]
    end

    it "注文がない日別献立は削除できる" do
      daily_menu = create(:daily_menu)

      daily_menu.destroy

      expect(described_class.exists?(daily_menu.id)).to be false
    end
  end

  # あとでモデルに検証を足しても DB の制約を確かめられるように、検証を通さずに保存する（save!(validate: false)）
  describe "DB の制約" do
    it "同じ提供日・同じ弁当の日別献立は保存できない" do
      bento = create(:bento)
      create(:daily_menu, bento: bento, served_on: Date.new(2026, 12, 7))

      duplicate = build(:daily_menu, bento: bento, served_on: Date.new(2026, 12, 7))

      expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "提供数上限が 0 なら保存できる" do
      daily_menu = create(:daily_menu, capacity: 0)

      expect(daily_menu.reload.capacity).to eq 0
    end

    it "提供数上限が 0 未満だと保存できない" do
      daily_menu = build(:daily_menu, capacity: -1)

      expect { daily_menu.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid)
    end
  end
end

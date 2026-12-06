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

  describe "削除" do
    it "注文がある日別献立は削除できない（キャンセル済みの注文でも）" do
      daily_menu = create(:daily_menu)
      create(:order, daily_menu: daily_menu, status: "canceled")

      expect(daily_menu.destroy).to be false
      expect(described_class.exists?(daily_menu.id)).to be true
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

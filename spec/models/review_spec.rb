require "rails_helper"

RSpec.describe Review do
  describe "関連" do
    it "注文に属する" do
      order = create(:order)
      review = create(:review, order: order)

      expect(review.order).to eq order
    end
  end

  describe "DB の制約" do
    it "同じ注文への2件目の評価は保存できない" do
      order = create(:order)
      create(:review, order: order)

      expect { create(:review, order: order) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "評価が 0 だと保存できない" do
      expect { create(:review, rating: 0) }.to raise_error(ActiveRecord::StatementInvalid)
    end

    it "評価が 6 だと保存できない" do
      expect { create(:review, rating: 6) }.to raise_error(ActiveRecord::StatementInvalid)
    end
  end
end

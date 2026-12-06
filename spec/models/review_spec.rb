require "rails_helper"

RSpec.describe Review do
  describe "関連" do
    it "注文に属する" do
      order = create(:order, status: "received")
      review = create(:review, order: order)

      expect(review.order).to eq order
    end
  end

  # あとでモデルに検証を足しても DB の制約を確かめられるように、検証を通さずに保存する（save!(validate: false)）
  describe "DB の制約" do
    it "同じ注文への2件目の評価は保存できない" do
      order = create(:order, status: "received")
      create(:review, order: order)
      duplicate = build(:review, order: order)

      expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "評価が 1 なら保存できる" do
      review = build(:review, rating: 1)

      review.save!(validate: false)

      expect(review.reload.rating).to eq 1
    end

    it "評価が 0 だと保存できない" do
      review = build(:review, rating: 0)

      expect { review.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid)
    end

    it "評価が 6 だと保存できない" do
      review = build(:review, rating: 6)

      expect { review.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid)
    end
  end
end

require "rails_helper"

RSpec.describe Order do
  describe "関連" do
    it "利用者・日別献立・配達エリアに属する" do
      user = create(:user, name: "山田 太郎")
      daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 7))
      delivery_area = create(:delivery_area, name: "渋谷区神南一丁目")
      order = create(:order, user: user, daily_menu: daily_menu, delivery_area: delivery_area)

      expect(order.user.name).to eq "山田 太郎"
      expect(order.daily_menu.served_on).to eq Date.new(2026, 12, 7)
      expect(order.delivery_area.name).to eq "渋谷区神南一丁目"
    end

    it "手動注文は、生成元の定期注文設定を持たない" do
      order = create(:order, subscription: nil)

      expect(order.reload.subscription).to be_nil
    end

    it "評価を1件持つ" do
      order = create(:order, status: "received")
      review = create(:review, order: order)

      expect(order.review).to eq review
    end
  end

  describe "小計（subtotal_for）" do
    it "手動注文（割引単価 0）は、単価 600円 × 2個 で 1,200円" do
      order = build(:order, unit_price: 600, unit_discount: 0)

      expect(order.subtotal_for(2)).to eq 1_200
    end

    it "定期注文由来（割引単価 50）は、（600円 − 50円）× 2個 で 1,100円" do
      order = build(:order, unit_price: 600, unit_discount: 50)

      expect(order.subtotal_for(2)).to eq 1_100
    end

    it "割引単価（50円）が単価（30円）より大きいときは、マイナスにせず 0円" do
      order = build(:order, unit_price: 30, unit_discount: 50)

      expect(order.subtotal_for(3)).to eq 0
    end

    it "注文の個数（2個）ではなく、引数の個数（3個）で計算する" do
      order = build(:order, unit_price: 600, unit_discount: 0, quantity: 2)

      # 600円 × 3個
      expect(order.subtotal_for(3)).to eq 1_800
    end
  end

  describe "合計（total_for）" do
    it "単価 600円 × 1個 は、小計 600円 ＋ 消費税 48円 で 648円" do
      order = build(:order, unit_price: 600, unit_discount: 0)

      expect(order.total_for(1)).to eq 648
    end

    it "単価 600円 × 2個 は、小計 1,200円 ＋ 消費税 96円 で 1,296円" do
      order = build(:order, unit_price: 600, unit_discount: 0)

      expect(order.total_for(2)).to eq 1_296
    end

    it "単価 600円 × 3個 は、小計 1,800円 ＋ 消費税 144円 で 1,944円" do
      order = build(:order, unit_price: 600, unit_discount: 0)

      expect(order.total_for(3)).to eq 1_944
    end

    it "定期注文由来（割引単価 50）の 2個 は、小計 1,100円 ＋ 消費税 88円 で 1,188円" do
      order = build(:order, unit_price: 600, unit_discount: 50)

      expect(order.total_for(2)).to eq 1_188
    end

    it "単価 333円 × 1個 は、消費税 26.64円を切り捨てて 26円なので、359円" do
      order = build(:order, unit_price: 333, unit_discount: 0)

      expect(order.total_for(1)).to eq 359
    end

    it "消費税は、1個ずつではなく小計に掛ける（単価 99円 × 3個 は、小計 297円 ＋ 消費税 23円 で 320円）" do
      order = build(:order, unit_price: 99, unit_discount: 0)

      # 1個ずつ切り捨てると 7円 × 3個 で 21円になる。小計 297円に掛けると 23.76円で、切り捨てて 23円
      expect(order.total_for(3)).to eq 320
    end

    it "単価 0円は、3個でも 0円" do
      order = build(:order, unit_price: 0, unit_discount: 0)

      expect(order.total_for(3)).to eq 0
    end

    it "割引単価（50円）が単価（30円）より大きいときは 0円で、割引単価は 50円のまま" do
      order = build(:order, unit_price: 30, unit_discount: 50)

      expect(order.total_for(3)).to eq 0
      expect(order.unit_discount).to eq 50
    end
  end

  describe "合計金額に含まれる消費税（included_tax）" do
    it "税率を 10% に変えても、合計金額 1,296円・小計 1,200円の注文は 96円のまま" do
      order = create(:order, unit_price: 600, unit_discount: 0, quantity: 2, total_price: 1_296)
      stub_const("ConsumptionTax::RATE_PERCENT", 10)

      expect(order.reload.included_tax).to eq 96
      expect(order.total_price).to eq 1_296
    end

    it "保存済みの合計金額 1,296円 から、小計 1,200円（600円 × 2個）を引いた 96円" do
      order = build(:order, unit_price: 600, unit_discount: 0, quantity: 2, total_price: 1_296)

      expect(order.included_tax).to eq 96
    end

    it "定期注文由来は、合計金額 1,188円 から、割引後の小計 1,100円（550円 × 2個）を引いた 88円" do
      order = build(:order, unit_price: 600, unit_discount: 50, quantity: 2, total_price: 1_188)

      expect(order.included_tax).to eq 88
    end

    # 税率 10% のときに作られた注文（小計 1,200円・合計金額 1,320円）は、税率が変わったあとも 120円のまま
    it "税率からは計算せず、保存済みの合計金額が 1,320円なら、同じ小計 1,200円でも 120円になる" do
      order = build(:order, unit_price: 600, unit_discount: 0, quantity: 2, total_price: 1_320)

      expect(order.included_tax).to eq 120
    end
  end

  # あとでモデルに検証を足しても DB の制約を確かめられるように、検証を通さずに保存する（save!(validate: false)）
  describe "DB の制約" do
    it "ステータスは、指定しなければ注文済（ordered）になる" do
      order = create(:order)

      expect(order.reload.status).to eq "ordered"
    end

    it "ステータスが3つ以外だと保存できない" do
      order = build(:order, status: "shipped")

      expect { order.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid)
    end

    it "個数が 3、ステータスがキャンセル済（canceled）なら保存できる" do
      order = build(:order, quantity: 3, status: "canceled")

      order.save!(validate: false)

      expect(order.reload).to have_attributes(quantity: 3, status: "canceled")
    end

    it "個数が 0 だと保存できない" do
      order = build(:order, quantity: 0)

      expect { order.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid)
    end

    it "個数が 4 だと保存できない" do
      order = build(:order, quantity: 4)

      expect { order.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid)
    end
  end
end

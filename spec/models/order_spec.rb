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

  describe "合計金額に含まれる消費税（included_tax）" do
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

  describe "提供日がその月の注文（served_in_month）" do
    it "月の最初の日と最後の日の注文は入り、前の月の末日と次の月の1日の注文は入らない" do
      first_day = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 1)))
      last_day = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 31)))
      create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 11, 30)))
      create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2027, 1, 1)))

      expect(described_class.served_in_month(Date.new(2026, 12, 15))).to contain_exactly(first_day, last_day)
    end

    it "注文した日が11月でも、提供日が12月なら、12月の注文に入る" do
      order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 1)),
                             created_at: Time.zone.local(2026, 11, 20, 12, 0, 0))

      expect(described_class.served_in_month(Date.new(2026, 12, 1))).to contain_exactly(order)
      expect(described_class.served_in_month(Date.new(2026, 11, 1))).to be_empty
    end
  end

  describe "提供日がその日の注文（served_on）" do
    it "その日の注文は入り、前の日と次の日の注文は入らない" do
      order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))
      create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 2)))
      create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 4)))

      expect(described_class.served_on(Date.new(2026, 12, 3))).to contain_exactly(order)
    end

    it "注文した日が別の日でも、提供日がその日なら入る" do
      order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)),
                             created_at: Time.zone.local(2026, 11, 20, 12, 0, 0))

      expect(described_class.served_on(Date.new(2026, 12, 3))).to contain_exactly(order)
      expect(described_class.served_on(Date.new(2026, 11, 20))).to be_empty
    end
  end

  describe "配達する順（in_delivery_order）" do
    it "配達エリアの郵便番号の小さい順に並び、同じエリアの中は配達先住所の順に並ぶ" do
      daily_menu = create(:daily_menu)
      udagawa = create(:delivery_area, name: "渋谷区宇田川町", postal_code: "1500042")
      jinnan = create(:delivery_area, name: "渋谷区神南一丁目", postal_code: "1500041")
      udagawa_order = create(:order, daily_menu: daily_menu, delivery_area: udagawa,
                                     delivery_address: "渋谷区宇田川町2-1")
      jinnan_second = create(:order, daily_menu: daily_menu, delivery_area: jinnan, delivery_address: "渋谷区神南1-4-8")
      jinnan_first = create(:order, daily_menu: daily_menu, delivery_area: jinnan, delivery_address: "渋谷区神南1-2-3")

      expect(described_class.in_delivery_order).to eq [jinnan_first, jinnan_second, udagawa_order]
    end

    it "配達エリアも配達先住所も同じ注文は、先に注文したほうが先に並ぶ" do
      daily_menu = create(:daily_menu)
      jinnan = create(:delivery_area, postal_code: "1500041")
      first = create(:order, daily_menu: daily_menu, delivery_area: jinnan, delivery_address: "渋谷区神南1-2-3")
      second = create(:order, daily_menu: daily_menu, delivery_area: jinnan, delivery_address: "渋谷区神南1-2-3")

      expect(described_class.in_delivery_order).to eq [first, second]
    end
  end

  describe "請求額（billed_amount）" do
    it "注文済・受取済は合計金額、キャンセル済は 0" do
      expect(build(:order, status: "ordered", total_price: 1296).billed_amount).to eq 1296
      expect(build(:order, status: "received", total_price: 648).billed_amount).to eq 648
      expect(build(:order, status: "canceled", total_price: 1296).billed_amount).to eq 0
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

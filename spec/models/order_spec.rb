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

  describe "個数" do
    it "1個・3個は保存できる" do
      expect(build(:order, quantity: 1)).to be_valid
      expect(build(:order, quantity: 3)).to be_valid
    end

    it "0個は保存できず、「個数を選択してください」と出る" do
      order = build(:order, quantity: 0)

      expect(order).not_to be_valid
      expect(order.errors.full_messages).to eq ["個数を選択してください"]
    end

    it "4個は保存できない" do
      order = build(:order, quantity: 4)

      expect(order).not_to be_valid
      expect(order.errors.full_messages).to eq ["個数を選択してください"]
    end

    it "空・小数（1.5）・数字でない文字は保存できない" do
      expect(build(:order, quantity: nil)).not_to be_valid
      expect(build(:order, quantity: "1.5")).not_to be_valid
      expect(build(:order, quantity: "二")).not_to be_valid
    end
  end

  describe "配達エリア" do
    it "空だと保存できず、「配達エリアを選択してください」と出る" do
      order = build(:order, delivery_area: nil)

      expect(order).not_to be_valid
      expect(order.errors.full_messages).to eq ["配達エリアを選択してください"]
    end

    # 注文のあとで無効になった配達エリアの注文も、ステータスの変更などで保存できる
    it "無効な配達エリアでも、注文を受け付けるとき以外の保存は通る" do
      order = build(:order, delivery_area: create(:delivery_area, active: false))

      expect(order).to be_valid
    end
  end

  describe "配達先住所" do
    it "空だと保存できず、「配達先住所を入力してください」と出る" do
      order = build(:order, delivery_address: "")

      expect(order).not_to be_valid
      expect(order.errors.full_messages).to eq ["配達先住所を入力してください"]
    end

    it "空白だけ（全角の空白を含む）だと保存できない" do
      order = build(:order, delivery_address: " 　 ")

      expect(order).not_to be_valid
    end

    it "255文字は保存できる" do
      expect(build(:order, delivery_address: "あ" * 255)).to be_valid
    end

    it "256文字は保存できず、「配達先住所は255文字以内で入力してください」と出る" do
      order = build(:order, delivery_address: "あ" * 256)

      expect(order).not_to be_valid
      expect(order.errors.full_messages).to eq ["配達先住所は255文字以内で入力してください"]
    end

    it "前後の空白（全角も）を取り除いて保存する。途中の空白は残す" do
      order = create(:order, delivery_address: "　 渋谷区神南1-2-3 ○○ビル 5F 　")

      expect(order.delivery_address).to eq "渋谷区神南1-2-3 ○○ビル 5F"
    end
  end

  describe "手動注文を組み立てる（build_manual）" do
    it "単価に弁当の価格（600円）、割引単価に 0 を入れる。利用者と日別献立は、渡したものになる" do
      user = create(:user)
      daily_menu = create(:daily_menu, bento: create(:bento, price: 600))

      order = described_class.build_manual(user: user, daily_menu: daily_menu)

      expect(order).to have_attributes(user: user, daily_menu: daily_menu, unit_price: 600, unit_discount: 0)
      expect(order).to be_new_record
    end

    it "入力を渡さないと、個数は1個、配達エリアと配達先住所は空になる" do
      order = described_class.build_manual(user: create(:user), daily_menu: create(:daily_menu))

      expect(order).to have_attributes(quantity: 1, delivery_area: nil, delivery_address: nil)
    end

    it "入力（2個・配達エリア・配達先住所）を渡すと、その値が入る" do
      delivery_area = create(:delivery_area)

      order = described_class.build_manual(
        user: create(:user), daily_menu: create(:daily_menu),
        attributes: { quantity: 2, delivery_area_id: delivery_area.id, delivery_address: "渋谷区神南1-2-3" }
      )

      expect(order).to have_attributes(quantity: 2, delivery_area: delivery_area, delivery_address: "渋谷区神南1-2-3")
    end

    it "個数を含まない入力を渡すと、個数は空のままで、1個にはしない" do
      order = described_class.build_manual(user: create(:user), daily_menu: create(:daily_menu),
                                           attributes: { delivery_address: "渋谷区神南1-2-3" })

      expect(order.quantity).to be_nil
    end
  end

  describe "直近の注文の配達エリアと配達先住所を入れる（use_latest_delivery）" do
    it "作成日時がいちばん新しい注文の値が入る。古い注文の値は入らない" do
      user = create(:user)
      daily_menu = create(:daily_menu)
      old_area = create(:delivery_area, name: "新宿区西新宿二丁目")
      latest_area = create(:delivery_area, name: "渋谷区神南一丁目")
      # 新しい注文を先に作って、作った順（ID の順）ではなく作成日時で選ぶことを確かめる
      create(:order, user: user, daily_menu: daily_menu, delivery_area: latest_area,
                     delivery_address: "渋谷区神南1-2-3", created_at: Time.zone.local(2026, 12, 2, 12, 0, 0))
      create(:order, user: user, daily_menu: daily_menu, delivery_area: old_area,
                     delivery_address: "新宿区西新宿2-8-1", created_at: Time.zone.local(2026, 12, 1, 12, 0, 0))
      order = described_class.build_manual(user: user, daily_menu: daily_menu)

      order.use_latest_delivery

      expect(order).to have_attributes(delivery_area: latest_area, delivery_address: "渋谷区神南1-2-3")
    end

    it "直近の注文がキャンセル済みでも、その値が入る" do
      user = create(:user)
      daily_menu = create(:daily_menu)
      delivery_area = create(:delivery_area)
      create(:order, user: user, daily_menu: daily_menu, delivery_area: delivery_area,
                     delivery_address: "渋谷区神南1-2-3", status: "canceled")
      order = described_class.build_manual(user: user, daily_menu: daily_menu)

      order.use_latest_delivery

      expect(order).to have_attributes(delivery_area: delivery_area, delivery_address: "渋谷区神南1-2-3")
    end

    it "直近の注文が定期注文由来でも、その値が入る" do
      user = create(:user)
      daily_menu = create(:daily_menu)
      delivery_area = create(:delivery_area)
      create(:order, user: user, daily_menu: daily_menu, delivery_area: delivery_area,
                     delivery_address: "渋谷区神南1-2-3", subscription: create(:subscription, user: user))
      order = described_class.build_manual(user: user, daily_menu: daily_menu)

      order.use_latest_delivery

      expect(order).to have_attributes(delivery_area: delivery_area, delivery_address: "渋谷区神南1-2-3")
    end

    it "過去に注文が無ければ、どちらも空のまま" do
      order = described_class.build_manual(user: create(:user), daily_menu: create(:daily_menu))

      order.use_latest_delivery

      expect(order).to have_attributes(delivery_area: nil, delivery_address: nil)
    end

    it "直近の注文の配達エリアが無効になっていたら、配達エリアも配達先住所も空のまま" do
      user = create(:user)
      daily_menu = create(:daily_menu)
      # 1つ前の注文の配達エリアは有効だが、さかのぼって使うことはしない
      create(:order, user: user, daily_menu: daily_menu, delivery_area: create(:delivery_area),
                     delivery_address: "新宿区西新宿2-8-1", created_at: Time.zone.local(2026, 12, 1, 12, 0, 0))
      create(:order, user: user, daily_menu: daily_menu, delivery_area: create(:delivery_area, active: false),
                     delivery_address: "渋谷区神南1-2-3", created_at: Time.zone.local(2026, 12, 2, 12, 0, 0))
      order = described_class.build_manual(user: user, daily_menu: daily_menu)

      order.use_latest_delivery

      expect(order).to have_attributes(delivery_area: nil, delivery_address: nil)
    end

    it "ほかの利用者の注文の値は入らない" do
      daily_menu = create(:daily_menu)
      create(:order, user: create(:user), daily_menu: daily_menu, delivery_address: "新宿区西新宿2-8-1")
      order = described_class.build_manual(user: create(:user), daily_menu: daily_menu)

      order.use_latest_delivery

      expect(order).to have_attributes(delivery_area: nil, delivery_address: nil)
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

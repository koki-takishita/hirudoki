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
    it "単価 600円は、1個で 648円、2個で 1,296円、3個で 1,944円（小計に消費税 8% を足す）" do
      order = build(:order, unit_price: 600, unit_discount: 0)

      # 小計 600円 ＋ 消費税 48円
      expect(order.total_for(1)).to eq 648
      # 小計 1,200円 ＋ 消費税 96円
      expect(order.total_for(2)).to eq 1_296
      # 小計 1,800円 ＋ 消費税 144円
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

  describe "定期注文設定から注文を組み立てる（build_from_subscription）" do
    it "利用者・個数・配達エリア・配達先住所は設定の値で、生成元の設定を持つ" do
      delivery_area = create(:delivery_area)
      subscription = create(:subscription, quantity: 2, delivery_area: delivery_area, delivery_address: "渋谷区神南1-2-3")
      daily_menu = create(:daily_menu)

      order = described_class.build_from_subscription(subscription, daily_menu)

      expect(order).to have_attributes(user: subscription.user, subscription: subscription, daily_menu: daily_menu,
                                       quantity: 2, delivery_area: delivery_area, delivery_address: "渋谷区神南1-2-3")
      expect(order).to be_new_record
    end

    it "単価に弁当の価格（600円）、割引単価に 50 を入れ、合計金額は (600 − 50) × 2 ＋ 消費税 88 ＝ 1,188円" do
      subscription = create(:subscription, quantity: 2)
      daily_menu = create(:daily_menu, bento: create(:bento, price: 600))

      order = described_class.build_from_subscription(subscription, daily_menu)

      expect(order).to have_attributes(unit_price: 600, unit_discount: 50, total_price: 1188, status: "ordered")
    end

    it "弁当の価格が割引額より安い（30円）ときは、合計金額は 0円" do
      subscription = create(:subscription, quantity: 3)
      daily_menu = create(:daily_menu, bento: create(:bento, price: 30))

      order = described_class.build_from_subscription(subscription, daily_menu)

      expect(order).to have_attributes(unit_price: 30, unit_discount: 50, total_price: 0)
    end

    it "締切のあとや残数 0 でも、そのまま保存できる（受け付けるときだけの条件は確かめない）" do
      subscription = create(:subscription, quantity: 2)
      daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 7), capacity: 0)

      order = described_class.build_from_subscription(subscription, daily_menu)

      expect(order.save).to be true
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

  # 今日を 2026/12/03（木）とする。注文を受け付ける提供日（当日〜14日先）は 12/3〜12/17
  describe "注文を受け付ける（place）" do
    def manual_order(daily_menu:, quantity: 1, user: create(:user), delivery_area: create(:delivery_area))
      described_class.build_manual(
        user: user, daily_menu: daily_menu,
        attributes: { quantity: quantity, delivery_area_id: delivery_area.id, delivery_address: "渋谷区神南1-2-3" }
      )
    end

    describe "保存される注文" do
      it "600円の弁当を2個注文すると、単価 600・割引単価 0・合計金額 1,296・注文済・手動注文で保存し、true を返す" do
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), bento: create(:bento, price: 600))
        order = manual_order(daily_menu: daily_menu, quantity: 2)

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be true
        # 合計金額は、小計 1,200円（600円 × 2個）＋ 消費税 96円
        expect(order.reload).to have_attributes(quantity: 2, unit_price: 600, unit_discount: 0, total_price: 1_296,
                                                status: "ordered", subscription_id: nil)
      end

      it "注文のあとに弁当の価格を 700円に変えても、注文の単価 600・合計金額 1,296 は変わらない" do
        bento = create(:bento, price: 600)
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), bento: bento)
        order = manual_order(daily_menu: daily_menu, quantity: 2)
        order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))

        bento.update!(price: 700)

        expect(order.reload).to have_attributes(unit_price: 600, total_price: 1_296)
      end

      it "組み立ててから保存するまでの間に弁当の価格が 700円に変わったら、保存の時点の 700円を控える" do
        bento = create(:bento, price: 600)
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), bento: bento)
        order = manual_order(daily_menu: daily_menu, quantity: 1)
        Bento.find(bento.id).update!(price: 700)

        order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))

        # 合計金額は、700円 ＋ 消費税 56円
        expect(order.reload).to have_attributes(unit_price: 700, total_price: 756)
      end

      it "価格 0円の弁当は、単価 0・合計金額 0 で保存する" do
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), bento: create(:bento, price: 0))
        order = manual_order(daily_menu: daily_menu, quantity: 3)

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be true
        expect(order.reload).to have_attributes(unit_price: 0, total_price: 0)
      end

      it "注文を受け付けるときだけの条件は、あとの保存では確かめない（締切後・非販売・無効な配達エリア・売り切れでも、受取済にできる）" do
        bento = create(:bento)
        # 上限 3 の献立に 3個注文するので、注文のあとは売り切れ（残数 0）で、同じ提供日の合計も上限の 3個
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), bento: bento, capacity: 3)
        delivery_area = create(:delivery_area)
        placed_order = manual_order(daily_menu: daily_menu, delivery_area: delivery_area, quantity: 3)
        placed_order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))
        bento.update!(for_sale: false)
        delivery_area.update!(active: false)
        travel_to Time.zone.local(2026, 12, 3, 10, 0, 1)
        # place を呼んだ注文は、変える前の弁当・配達エリアと、place に渡した時刻を持ったままなので、取り直す
        order = described_class.find(placed_order.id)

        order.update!(status: "received")

        expect(order.reload.status).to eq "received"
      end
    end

    describe "締切（提供日当日の 10:00）" do
      it "当日の 9:59:59 は注文できる" do
        order = manual_order(daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 59, 59))).to be true
      end

      it "当日の 10:00:00 ちょうどは注文できる" do
        order = manual_order(daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))

        expect(order.place(at: Time.zone.local(2026, 12, 3, 10, 0, 0))).to be true
      end

      it "秒未満は切り捨てて比べるので、当日の 10:00:00.999 は注文できる" do
        order = manual_order(daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))

        expect(order.place(at: Time.zone.local(2026, 12, 3, 10, 0, 0.999))).to be true
      end

      it "当日の 10:00:01 は注文できず、「受付期限を過ぎたため、注文できません」と出て、保存されない" do
        order = manual_order(daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))

        expect(order.place(at: Time.zone.local(2026, 12, 3, 10, 0, 1))).to be false
        expect(order.errors.full_messages).to eq ["受付期限を過ぎたため、注文できません"]
        expect(described_class.count).to eq 0
      end

      it "翌日（12/4）の献立は、当日の 10:00:01 でも注文できる" do
        order = manual_order(daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 4)))

        expect(order.place(at: Time.zone.local(2026, 12, 3, 10, 0, 1))).to be true
      end

      it "昨日（12/2）の献立は注文できず、「受付期限を過ぎたため、注文できません」と出る" do
        order = manual_order(daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 2)))

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.errors.full_messages).to eq ["受付期限を過ぎたため、注文できません"]
      end
    end

    describe "提供日の範囲（当日〜14日先）" do
      it "14日先（12/17）の献立は注文できる" do
        order = manual_order(daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 17)))

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be true
      end

      it "当日の締切を過ぎても、14日先は 12/17 のまま（12/17 は注文でき、12/18 は注文できない）" do
        last_day_order = manual_order(daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 17)))
        next_day_order = manual_order(daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 18)))

        expect(last_day_order.place(at: Time.zone.local(2026, 12, 3, 10, 0, 1))).to be true
        expect(next_day_order.place(at: Time.zone.local(2026, 12, 3, 10, 0, 1))).to be false
      end

      it "15日先（12/18）の献立は注文できず、14日先までと出て、保存されない" do
        order = manual_order(daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 18)))

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.errors.full_messages).to eq ["この提供日の注文は、まだ受け付けていません。注文できるのは14日先までです"]
        expect(described_class.count).to eq 0
      end
    end

    describe "個数（1〜3個）" do
      it "0個は注文できず、「個数を選択してください」とだけ出る" do
        order = manual_order(daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)), quantity: 0)

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.errors.full_messages).to eq ["個数を選択してください"]
      end

      it "4個は注文できず、「個数を選択してください」とだけ出る" do
        order = manual_order(daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)), quantity: 4)

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.errors.full_messages).to eq ["個数を選択してください"]
        expect(described_class.count).to eq 0
      end

      # 2.5 は、数値に直すと 2 になる。2 として残数を判定すると、理由が2つ出てしまう
      it "小数（2.5）は、残数 1 の献立でも、「個数を選択してください」とだけ出る（残りが足りないとは出ない）" do
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), capacity: 1)
        order = manual_order(daily_menu: daily_menu, quantity: "2.5")

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.errors.full_messages).to eq ["個数を選択してください"]
      end

      it "個数が空でも、エラーにならずに「個数を選択してください」と出る" do
        order = manual_order(daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)), quantity: nil)

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.errors.full_messages).to eq ["個数を選択してください"]
      end
    end

    describe "残数" do
      it "残数 2（上限 5 − 注文済 3）の献立に、2個は注文できる" do
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), capacity: 5)
        create(:order, daily_menu: daily_menu, quantity: 3)

        order = manual_order(daily_menu: daily_menu, quantity: 2)

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be true
      end

      it "残数 2 の献立に、3個は注文できず、あと2個までと出て、保存されない" do
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), capacity: 5)
        create(:order, daily_menu: daily_menu, quantity: 3)
        order = manual_order(daily_menu: daily_menu, quantity: 3)

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.errors.full_messages).to eq ["残りが足りないため、3個は注文できません。あと2個まで注文できます"]
        # 先にあった1件のまま
        expect(described_class.count).to eq 1
      end

      it "キャンセル済みの注文は残数から引かない（上限 3 にキャンセル済 3個の献立に、3個注文できる）" do
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), capacity: 3)
        create(:order, daily_menu: daily_menu, quantity: 3, status: "canceled")

        order = manual_order(daily_menu: daily_menu, quantity: 3)

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be true
      end

      it "受取済の注文は残数から引く（上限 3 に受取済 3個の献立は、1個も注文できず、売り切れと出る）" do
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), capacity: 3)
        create(:order, daily_menu: daily_menu, quantity: 3, status: "received")
        order = manual_order(daily_menu: daily_menu, quantity: 1)

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.errors.full_messages).to eq ["売り切れのため、注文できません"]
      end

      it "定期注文由来の注文も残数から引く（上限 5 に定期注文由来 3個の献立は、残数 2 なので 3個は注文できない）" do
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), capacity: 5)
        create(:order, daily_menu: daily_menu, quantity: 3, subscription: create(:subscription))
        order = manual_order(daily_menu: daily_menu, quantity: 3)

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.errors.full_messages).to eq ["残りが足りないため、3個は注文できません。あと2個まで注文できます"]
      end

      it "上限 5 に定期注文由来の 7個が入っている献立（残数 0）は、1個も注文できない" do
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), capacity: 5)
        create(:order, daily_menu: daily_menu, quantity: 3, subscription: create(:subscription))
        create(:order, daily_menu: daily_menu, quantity: 3, subscription: create(:subscription))
        create(:order, daily_menu: daily_menu, quantity: 1, subscription: create(:subscription))
        order = manual_order(daily_menu: daily_menu, quantity: 1)

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.errors.full_messages).to eq ["売り切れのため、注文できません"]
      end

      it "提供数上限が 0 の献立は、1個も注文できない" do
        order = manual_order(daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3), capacity: 0))

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
      end
    end

    describe "同じ提供日の注文は、1人あたり合計3個まで" do
      it "同じ提供日に 2個の注文がある利用者は、別の弁当の献立に 1個は注文できる" do
        user = create(:user)
        japanese_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3),
                                            bento: create(:bento, bento_type: "japanese"))
        western_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3),
                                           bento: create(:bento, bento_type: "western"))
        create(:order, user: user, daily_menu: japanese_menu, quantity: 2)
        order = manual_order(daily_menu: western_menu, user: user, quantity: 1)

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be true
      end

      it "同じ提供日に 2個の注文がある利用者は、別の弁当の献立に 2個は注文できず、あと1個までと出て、保存されない" do
        user = create(:user)
        japanese_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3),
                                            bento: create(:bento, bento_type: "japanese"))
        western_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3),
                                           bento: create(:bento, bento_type: "western"))
        create(:order, user: user, daily_menu: japanese_menu, quantity: 2)
        order = manual_order(daily_menu: western_menu, user: user, quantity: 2)

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.errors.full_messages).to eq ["同じ提供日の注文は、合わせて3個までです。この日はすでに2個注文しているため、あと1個まで注文できます"]
        # 先にあった1件のまま
        expect(described_class.count).to eq 1
      end

      it "同じ献立に、1個と 2個の2回に分けて注文できる。そのあとは 1個も注文できず、これ以上注文できないと出る" do
        user = create(:user)
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), capacity: 10)

        manual_order(daily_menu: daily_menu, user: user, quantity: 1).place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))
        manual_order(daily_menu: daily_menu, user: user, quantity: 2).place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))
        order = manual_order(daily_menu: daily_menu, user: user, quantity: 1)

        expect(described_class.pluck(:quantity)).to contain_exactly(1, 2)
        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.errors.full_messages).to eq ["同じ提供日の注文は、合わせて3個までです。この日はすでに3個注文しているため、これ以上注文できません"]
      end

      it "キャンセル済みの注文は数えない（同じ提供日にキャンセル済 3個だけの利用者は、3個注文できる）" do
        user = create(:user)
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), capacity: 10)
        create(:order, user: user, daily_menu: daily_menu, quantity: 3, status: "canceled")

        order = manual_order(daily_menu: daily_menu, user: user, quantity: 3)

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be true
      end

      it "受取済の注文は数える（同じ提供日に受取済 2個がある利用者は、2個注文できない）" do
        user = create(:user)
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), capacity: 10)
        create(:order, user: user, daily_menu: daily_menu, quantity: 2, status: "received")

        order = manual_order(daily_menu: daily_menu, user: user, quantity: 2)

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
      end

      it "定期注文由来の注文も数える（同じ提供日に定期注文由来 2個がある利用者は、2個は注文できず、1個は注文できる）" do
        user = create(:user)
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), capacity: 10)
        create(:order, user: user, daily_menu: daily_menu, quantity: 2, subscription: create(:subscription, user: user))

        two_order = manual_order(daily_menu: daily_menu, user: user, quantity: 2)
        one_order = manual_order(daily_menu: daily_menu, user: user, quantity: 1)

        expect(two_order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(one_order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be true
      end

      it "別の提供日（12/4）の注文は数えない（12/4 に 3個の注文がある利用者は、12/3 に 3個注文できる）" do
        user = create(:user)
        create(:order, user: user, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 4)), quantity: 3)
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), capacity: 10)

        order = manual_order(daily_menu: daily_menu, user: user, quantity: 3)

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be true
      end

      it "ほかの利用者の注文は数えない（ほかの利用者が同じ提供日に 3個注文していても、3個注文できる）" do
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), capacity: 10)
        create(:order, user: create(:user), daily_menu: daily_menu, quantity: 3)

        order = manual_order(daily_menu: daily_menu, quantity: 3)

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be true
      end

      it "残数（1）も合計3個まで（すでに 2個）も超える 2個の注文には、両方の理由が出る" do
        user = create(:user)
        japanese_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3),
                                            bento: create(:bento, bento_type: "japanese"))
        western_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), capacity: 1,
                                           bento: create(:bento, bento_type: "western"))
        create(:order, user: user, daily_menu: japanese_menu, quantity: 2)
        order = manual_order(daily_menu: western_menu, user: user, quantity: 2)

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.errors.full_messages).to eq [
          "残りが足りないため、2個は注文できません。あと1個まで注文できます",
          "同じ提供日の注文は、合わせて3個までです。この日はすでに2個注文しているため、あと1個まで注文できます"
        ]
      end
    end

    describe "非販売の弁当・配達エリア・配達先住所" do
      it "非販売の弁当の献立は注文できず、保存されない" do
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), bento: create(:bento, for_sale: false))
        order = manual_order(daily_menu: daily_menu)

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.errors.full_messages).to eq ["この弁当は現在販売していないため、注文できません"]
        expect(described_class.count).to eq 0
      end

      it "無効な配達エリアを指定すると注文できず、保存されない" do
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3))
        order = manual_order(daily_menu: daily_menu, delivery_area: create(:delivery_area, active: false))

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.errors.full_messages).to eq ["配達エリアは、現在配達できるエリアから選んでください"]
        expect(described_class.count).to eq 0
      end

      it "無い ID の配達エリアを指定すると注文できず、「配達エリアを選択してください」と出る" do
        order = described_class.build_manual(
          user: create(:user), daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)),
          attributes: { quantity: 1, delivery_area_id: 0, delivery_address: "渋谷区神南1-2-3" }
        )

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.errors.full_messages).to eq ["配達エリアを選択してください"]
      end

      it "配達先住所が空で、献立が売り切れのときは、両方の理由が出る" do
        order = described_class.build_manual(
          user: create(:user), daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3), capacity: 0),
          attributes: { quantity: 1, delivery_area_id: create(:delivery_area).id, delivery_address: "" }
        )

        expect(order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.errors.full_messages).to contain_exactly("配達先住所を入力してください", "売り切れのため、注文できません")
      end
    end

    # 2つの注文が逆の順でロックを取り合うと、互いを待って止まるので、順番を固定している
    it "利用者の行、日別献立の行の順にロックしてから、注文を保存する" do
      order = manual_order(daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))
      sqls = []
      record_sql = ->(*, payload) { sqls << payload[:sql] }

      ActiveSupport::Notifications.subscribed(record_sql, "sql.active_record") do
        order.place(at: Time.zone.local(2026, 12, 3, 9, 0, 0))
      end

      lock_sqls = sqls.grep(/FOR UPDATE/)
      expect(lock_sqls.map { |sql| sql[/FROM "(\w+)"/, 1] }).to eq %w[users daily_menus]
      # 残数と合計3個までの判定（注文の個数を読む SQL）と保存は、2つのロックのあと
      first_orders_sql_index = sqls.index { |sql| sql.include?('"orders"') }
      expect(first_orders_sql_index).to be > sqls.index(lock_sqls.last)
    end
  end

  # 提供日は 2026/12/03（木）。締切は、その日の 10:00
  describe "利用者が個数の変更・キャンセルをできるか（changeable_by_user?）" do
    it "注文済の注文は、提供日の前日と、当日の 10:00:00 ちょうどまでは、できる" do
      order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))

      expect(order.changeable_by_user?(Time.zone.local(2026, 12, 2, 23, 59, 59))).to be true
      expect(order.changeable_by_user?(Time.zone.local(2026, 12, 3, 9, 59, 59))).to be true
      expect(order.changeable_by_user?(Time.zone.local(2026, 12, 3, 10, 0, 0))).to be true
    end

    it "秒未満は切り捨てて比べるので、当日の 10:00:00.9 は、できる" do
      order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))

      expect(order.changeable_by_user?(Time.zone.local(2026, 12, 3, 10, 0, 0.9))).to be true
    end

    it "注文済の注文でも、当日の 10:00:01 と、提供日の翌日は、できない" do
      order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))

      expect(order.changeable_by_user?(Time.zone.local(2026, 12, 3, 10, 0, 1))).to be false
      expect(order.changeable_by_user?(Time.zone.local(2026, 12, 4, 9, 0, 0))).to be false
    end

    it "受取済・キャンセル済の注文は、締切の前でも、できない" do
      daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3))
      received_order = create(:order, daily_menu: daily_menu, status: "received")
      canceled_order = create(:order, daily_menu: daily_menu, status: "canceled")

      expect(received_order.changeable_by_user?(Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
      expect(canceled_order.changeable_by_user?(Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
    end

    # 注文を受け付ける提供日（当日〜14日先）は、新しい注文だけの条件（課題の 1-4 は、条件を 3-2 と 3-5 の個数に限っている）
    it "提供日が14日より先の注文でも、できる（11/1 に、12/3 の注文）" do
      order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))

      expect(order.changeable_by_user?(Time.zone.local(2026, 11, 1, 9, 0, 0))).to be true
    end
  end

  describe "評価できるか（reviewable?）" do
    it "受取済で、評価がまだ無い注文は、評価できる" do
      order = create(:order, status: "received")

      expect(order.reviewable?).to be true
    end

    it "受取済でも、評価がもうある注文は、評価できない" do
      order = create(:order, status: "received")
      create(:review, order: order)

      expect(described_class.find(order.id).reviewable?).to be false
    end

    it "注文済・キャンセル済の注文は、評価できない" do
      daily_menu = create(:daily_menu)

      expect(create(:order, daily_menu: daily_menu, status: "ordered").reviewable?).to be false
      expect(create(:order, daily_menu: daily_menu, status: "canceled").reviewable?).to be false
    end

    it "ほかの注文に評価があっても、評価の無い受取済の注文は、評価できる" do
      daily_menu = create(:daily_menu)
      create(:review, order: create(:order, daily_menu: daily_menu, status: "received"))
      order = create(:order, daily_menu: daily_menu, status: "received")

      expect(order.reviewable?).to be true
    end
  end

  describe "個数を変える（change_quantity）" do
    describe "保存される個数と合計金額" do
      it "600円・2個（合計金額 1,296）の注文を 3個に変えると、個数 3・合計金額 1,944 で保存し、true を返す" do
        order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)),
                               quantity: 2, unit_price: 600, unit_discount: 0, total_price: 1_296)

        expect(order.change_quantity(3, at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be true
        # 合計金額は、小計 1,800円（600円 × 3個）＋ 消費税 144円
        expect(order.reload).to have_attributes(quantity: 3, unit_price: 600, total_price: 1_944, status: "ordered")
      end

      it "注文のあとに弁当の価格を 700円に変えても、控えた単価 600円で計算する（2個 → 3個で、合計金額 1,944）" do
        bento = create(:bento, price: 600)
        order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3), bento: bento),
                               quantity: 2, unit_price: 600, unit_discount: 0, total_price: 1_296)
        bento.update!(price: 700)

        order.change_quantity(3, at: Time.zone.local(2026, 12, 3, 9, 0, 0))

        # 700円で計算すると 2,268 になる
        expect(order.reload).to have_attributes(quantity: 3, unit_price: 600, total_price: 1_944)
      end

      it "定期注文由来（割引単価 50）の注文は、割引単価 50円のまま計算する（2個 → 3個で、合計金額 1,782）" do
        order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)),
                               subscription: create(:subscription), quantity: 2, unit_price: 600, unit_discount: 50,
                               total_price: 1_188)

        expect(order.change_quantity(3, at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be true
        # 小計 1,650円（（600円 − 50円）× 3個）＋ 消費税 132円
        expect(order.reload).to have_attributes(quantity: 3, unit_discount: 50, total_price: 1_782)
      end

      it "減らすこともできる（600円・3個 → 1個で、合計金額 648）" do
        order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)),
                               quantity: 3, unit_price: 600, unit_discount: 0, total_price: 1_944)

        expect(order.change_quantity(1, at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be true
        expect(order.reload).to have_attributes(quantity: 1, total_price: 648)
      end

      it "フォームから届く文字の「3」でも、3個に変える" do
        order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)), quantity: 2)

        expect(order.change_quantity("3", at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be true
        expect(order.reload.quantity).to eq 3
      end

      it "非販売になった弁当・無効になった配達エリアの注文でも、変えられる" do
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), bento: create(:bento, for_sale: false))
        order = create(:order, daily_menu: daily_menu, delivery_area: create(:delivery_area, active: false),
                               quantity: 1)

        expect(order.change_quantity(2, at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be true
        expect(order.reload.quantity).to eq 2
      end

      it "提供日が14日より先の注文でも、変えられる（11/1 に、12/3 の注文を変える）" do
        order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)), quantity: 1)

        expect(order.change_quantity(2, at: Time.zone.local(2026, 11, 1, 9, 0, 0))).to be true
      end
    end

    describe "締切（提供日当日の 10:00）" do
      it "当日の 10:00:00 ちょうどは、変えられる" do
        order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)), quantity: 1)

        expect(order.change_quantity(2, at: Time.zone.local(2026, 12, 3, 10, 0, 0))).to be true
        expect(order.reload.quantity).to eq 2
      end

      # 締切で断るときは、理由を errors に入れない（残数などの、個数の欄に出す理由と分ける）
      it "当日の 10:00:01 は、変えられず、false を返し、errors は空で、DB の個数（1個）と合計金額（648）は変わらない" do
        order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)),
                               quantity: 1, unit_price: 600, total_price: 648)

        expect(order.change_quantity(2, at: Time.zone.local(2026, 12, 3, 10, 0, 1))).to be false
        expect(order.errors).to be_empty
        expect(order.reload).to have_attributes(quantity: 1, total_price: 648)
      end

      it "当日の 10:00:01 に 4個を渡しても、個数の条件は判定せず、errors に個数の理由は入らない" do
        order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)), quantity: 2)

        expect(order.change_quantity(4, at: Time.zone.local(2026, 12, 3, 10, 0, 1))).to be false
        expect(order.errors).to be_empty
        expect(order.reload.quantity).to eq 2
      end
    end

    describe "ステータス" do
      it "受取済の注文は、締切の前でも変えられず、false を返し、errors は空で、DB の個数は変わらない" do
        order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)),
                               quantity: 1, status: "received")

        expect(order.change_quantity(2, at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.errors).to be_empty
        expect(order.reload).to have_attributes(quantity: 1, status: "received")
      end

      it "キャンセル済の注文は、変えられず、DB の個数は変わらない" do
        order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)),
                               quantity: 1, status: "canceled")

        expect(order.change_quantity(2, at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.reload).to have_attributes(quantity: 1, status: "canceled")
      end

      # 画面を開いたあとに、管理者が受取済に変えたとき。手元の注文は「注文済」のままなので、行をロックして読み直してから確かめる
      it "読み込んだあとに、別の操作で受取済に変わっていた注文は、変えられず、DB の個数は変わらない" do
        order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)), quantity: 1)
        described_class.find(order.id).update!(status: "received")

        expect(order.change_quantity(2, at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.reload).to have_attributes(quantity: 1, status: "received")
      end
    end

    describe "個数（1〜3個）" do
      it "0個・4個には変えられず、「個数を選択してください」とだけ出て、DB の個数は変わらない" do
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3))
        zero_order = create(:order, daily_menu: daily_menu, quantity: 2)
        four_order = create(:order, daily_menu: daily_menu, quantity: 2)

        expect(zero_order.change_quantity(0, at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(four_order.change_quantity(4, at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect([zero_order, four_order].map { |order| [order.errors.full_messages, order.reload.quantity] })
          .to eq [[["個数を選択してください"], 2], [["個数を選択してください"], 2]]
      end

      it "空には変えられず、エラーにならずに「個数を選択してください」と出る" do
        order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)), quantity: 2)

        expect(order.change_quantity("", at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.errors.full_messages).to eq ["個数を選択してください"]
        expect(order.reload.quantity).to eq 2
      end

      # 2.5 は、数値に直すと 2 になる。2 として残数を判定すると、理由が2つ出てしまう
      it "小数（2.5）には変えられず、残りが無い献立でも、「個数を選択してください」とだけ出る" do
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), capacity: 0)
        order = create(:order, daily_menu: daily_menu, quantity: 1, unit_price: 600, total_price: 648)

        expect(order.change_quantity("2.5", at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.errors.full_messages).to eq ["個数を選択してください"]
        expect(order.reload).to have_attributes(quantity: 1, total_price: 648)
      end
    end

    # 残数は、変更前のこの注文の個数を戻した上で判定する（課題の 1-4）
    describe "残数" do
      it "上限 5・この注文 2個・ほかの注文 3個（残数 0）の献立で、1個にも、2個のままにも変えられる（戻すと残数 2）" do
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), capacity: 5)
        create(:order, daily_menu: daily_menu, quantity: 3)
        order = create(:order, daily_menu: daily_menu, quantity: 2)

        expect(order.change_quantity(2, at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be true
        expect(order.change_quantity(1, at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be true
        expect(order.reload.quantity).to eq 1
      end

      it "上限 5・この注文 2個・ほかの注文 3個の献立で、3個には変えられず、2個までと出て、DB の個数と合計金額は変わらない" do
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), capacity: 5)
        create(:order, daily_menu: daily_menu, quantity: 3)
        order = create(:order, daily_menu: daily_menu, quantity: 2, unit_price: 600, total_price: 1_296)

        expect(order.change_quantity(3, at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.errors.full_messages).to eq ["残りが足りないため、3個には変更できません。2個までにしてください"]
        expect(order.reload).to have_attributes(quantity: 2, total_price: 1_296)
      end

      # 定期注文の生成は、提供数上限を超えて注文を作る。戻してから 0 未満を 0 にするので、減らす変更も断る
      it "上限 5 に合計 8個（この注文 2個・定期注文由来 6個）の献立では、1個に減らすことも断る（戻しても残数は 0）" do
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), capacity: 5)
        create(:order, daily_menu: daily_menu, quantity: 3, subscription: create(:subscription))
        create(:order, daily_menu: daily_menu, quantity: 3, subscription: create(:subscription))
        order = create(:order, daily_menu: daily_menu, quantity: 2)

        expect(order.change_quantity(1, at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.errors.full_messages).to eq ["残りが無いため、個数を変更できません"]
        expect(order.reload.quantity).to eq 2
      end

      it "キャンセル済みのほかの注文は、残数から引かない（上限 3・この注文 1個・キャンセル済 3個の献立で、3個に変えられる）" do
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), capacity: 3)
        create(:order, daily_menu: daily_menu, quantity: 3, status: "canceled")
        order = create(:order, daily_menu: daily_menu, quantity: 1)

        expect(order.change_quantity(3, at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be true
      end

      it "受取済のほかの注文は、残数から引く（上限 3・この注文 1個・受取済 2個の献立で、2個には変えられない）" do
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), capacity: 3)
        create(:order, daily_menu: daily_menu, quantity: 2, status: "received")
        order = create(:order, daily_menu: daily_menu, quantity: 1)

        expect(order.change_quantity(2, at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.errors.full_messages).to eq ["残りが足りないため、2個には変更できません。1個までにしてください"]
      end
    end

    # この注文の変更前の個数は、合計から引いて数える（課題の 1-4・3-5）
    describe "同じ提供日の注文は、1人あたり合計3個まで" do
      # 同じ提供日に、同じ弁当タイプの献立は1件までなので、別の注文は、洋食の弁当の献立に入れる
      def western_menu
        create(:daily_menu, served_on: Date.new(2026, 12, 3), bento: create(:bento, bento_type: "western"))
      end

      it "同じ提供日に別の注文 1個がある利用者は、1個 → 2個に変えられる" do
        user = create(:user)
        create(:order, user: user, quantity: 1, daily_menu: western_menu)
        order = create(:order, user: user, quantity: 1,
                               daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))

        expect(order.change_quantity(2, at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be true
        expect(order.reload.quantity).to eq 2
      end

      it "同じ提供日に別の注文 1個がある利用者は、1個 → 3個には変えられず、2個までと出て、DB の個数は変わらない" do
        user = create(:user)
        create(:order, user: user, quantity: 1, daily_menu: western_menu)
        order = create(:order, user: user, quantity: 1,
                               daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))

        expect(order.change_quantity(3, at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.errors.full_messages).to eq ["同じ提供日の注文は、合わせて3個までです。ほかの注文が1個あるため、2個までにしてください"]
        expect(order.reload.quantity).to eq 1
      end

      it "別の注文がキャンセル済みなら、合計に数えない（1個 → 3個に変えられる）" do
        user = create(:user)
        create(:order, user: user, quantity: 3, status: "canceled", daily_menu: western_menu)
        order = create(:order, user: user, quantity: 1,
                               daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))

        expect(order.change_quantity(3, at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be true
      end

      it "別の提供日（12/4）の注文と、ほかの利用者の注文は数えない（1個 → 3個に変えられる）" do
        user = create(:user)
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3))
        create(:order, user: user, quantity: 3, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 4)))
        create(:order, user: create(:user), quantity: 3, daily_menu: daily_menu)
        order = create(:order, user: user, quantity: 1, daily_menu: daily_menu)

        expect(order.change_quantity(3, at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be true
      end

      # ほかの注文だけで 3個になるのは、管理者がキャンセル済の注文を注文済に戻したときなど
      it "ほかの注文が 3個あるときは、個数を変えられないと出る" do
        user = create(:user)
        create(:order, user: user, quantity: 3, daily_menu: western_menu)
        order = create(:order, user: user, quantity: 2,
                               daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))

        expect(order.change_quantity(1, at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.errors.full_messages).to eq ["同じ提供日の注文は、合わせて3個までです。ほかの注文が3個あるため、個数を変更できません"]
      end

      it "残数（戻して 2）も合計3個まで（ほかの注文 1個）も超える 3個には、両方の理由が出る" do
        user = create(:user)
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), capacity: 3)
        create(:order, user: user, quantity: 1, daily_menu: daily_menu)
        order = create(:order, user: user, quantity: 1, daily_menu: daily_menu)

        expect(order.change_quantity(3, at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
        expect(order.errors.full_messages).to eq [
          "残りが足りないため、3個には変更できません。2個までにしてください",
          "同じ提供日の注文は、合わせて3個までです。ほかの注文が1個あるため、2個までにしてください"
        ]
      end
    end

    # 順番は、注文を受け付けるとき（place）と同じ「利用者 → 日別献立」。逆の順で取り合うと、互いを待って止まる
    it "利用者の行、日別献立の行、この注文の行の順にロックする" do
      order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)), quantity: 1)
      sqls = []
      record_sql = ->(*, payload) { sqls << payload[:sql] }

      ActiveSupport::Notifications.subscribed(record_sql, "sql.active_record") do
        order.change_quantity(2, at: Time.zone.local(2026, 12, 3, 9, 0, 0))
      end

      expect(sqls.grep(/FOR UPDATE/).map { |sql| sql[/FROM "(\w+)"/, 1] }).to eq %w[users daily_menus orders]
    end
  end

  describe "利用者がキャンセルする（cancel）" do
    it "注文済の注文を締切の前にキャンセルすると、キャンセル済になり、true を返す" do
      order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))

      expect(order.cancel(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be true
      expect(order.reload.status).to eq "canceled"
    end

    it "当日の 10:00:00 ちょうどは、キャンセルできる" do
      order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))

      expect(order.cancel(at: Time.zone.local(2026, 12, 3, 10, 0, 0))).to be true
      expect(order.reload.status).to eq "canceled"
    end

    it "当日の 10:00:01 は、キャンセルできず、false を返し、errors は空で、注文済のまま" do
      order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))

      expect(order.cancel(at: Time.zone.local(2026, 12, 3, 10, 0, 1))).to be false
      expect(order.errors).to be_empty
      expect(order.reload.status).to eq "ordered"
    end

    it "受取済の注文は、締切の前でもキャンセルできず、false を返し、errors は空で、受取済のまま" do
      order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)), status: "received")

      expect(order.cancel(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
      expect(order.errors).to be_empty
      expect(order.reload.status).to eq "received"
    end

    it "キャンセル済の注文は、もう一度キャンセルできない" do
      order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)), status: "canceled")

      expect(order.cancel(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
    end

    # 画面を開いたあとに、管理者が受取済に変えたとき。手元の注文は「注文済」のままなので、行をロックして読み直してから確かめる
    it "読み込んだあとに、別の操作で受取済に変わっていた注文は、キャンセルできず、受取済のまま" do
      order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))
      described_class.find(order.id).update!(status: "received")

      expect(order.cancel(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be false
      expect(order.reload.status).to eq "received"
    end

    it "キャンセルしても、合計金額（1,296円）と個数（2個）は変わらない" do
      order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)),
                             quantity: 2, unit_price: 600, total_price: 1_296)

      order.cancel(at: Time.zone.local(2026, 12, 3, 9, 0, 0))

      expect(order.reload).to have_attributes(status: "canceled", quantity: 2, total_price: 1_296)
    end

    it "キャンセルすると、その個数は残数に戻る（上限 5 に 2個の献立は、残数 3 → 5）" do
      daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), capacity: 5)
      order = create(:order, daily_menu: daily_menu, quantity: 2)

      order.cancel(at: Time.zone.local(2026, 12, 3, 9, 0, 0))

      expect(described_class.find(order.id).daily_menu.remaining_quantity).to eq 5
    end

    it "キャンセルすると、その個数は、同じ提供日の合計にも数えない（3個 → 0個）" do
      user = create(:user)
      order = create(:order, user: user, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)), quantity: 3)

      order.cancel(at: Time.zone.local(2026, 12, 3, 9, 0, 0))

      expect(user.ordered_quantity_on(Date.new(2026, 12, 3))).to eq 0
    end

    it "非販売になった弁当・無効になった配達エリアの注文でも、キャンセルできる" do
      daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), bento: create(:bento, for_sale: false))
      order = create(:order, daily_menu: daily_menu, delivery_area: create(:delivery_area, active: false))

      expect(order.cancel(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be true
      expect(order.reload.status).to eq "canceled"
    end

    it "定期注文由来の注文も、キャンセルできる" do
      order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)),
                             subscription: create(:subscription), unit_discount: 50)

      expect(order.cancel(at: Time.zone.local(2026, 12, 3, 9, 0, 0))).to be true
    end

    it "この注文の行だけをロックする（利用者・日別献立の行はロックしない）" do
      order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))
      sqls = []
      record_sql = ->(*, payload) { sqls << payload[:sql] }

      ActiveSupport::Notifications.subscribed(record_sql, "sql.active_record") do
        order.cancel(at: Time.zone.local(2026, 12, 3, 9, 0, 0))
      end

      expect(sqls.grep(/FOR UPDATE/).map { |sql| sql[/FROM "(\w+)"/, 1] }).to eq %w[orders]
    end
  end

  describe "管理者がステータスを変える（change_status）" do
    describe "締切を見ない" do
      it "締切のあと（提供日当日の 10:01）でも、注文済 → 受取済に変えられ、true を返す" do
        order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)), status: "ordered")

        travel_to Time.zone.local(2026, 12, 3, 10, 1, 0) do
          expect(order.change_status("received")).to be true
        end
        expect(order.reload.status).to eq "received"
      end

      it "締切のあと（提供日当日の 10:01）でも、注文済 → キャンセル済に変えられる" do
        order = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)), status: "ordered")

        travel_to Time.zone.local(2026, 12, 3, 10, 1, 0) do
          expect(order.change_status("canceled")).to be true
        end
        expect(order.reload.status).to eq "canceled"
      end
    end

    describe "残数を増やさない変更" do
      it "受取済 → 注文済に変えられる" do
        order = create(:order, status: "received")

        expect(order.change_status("ordered")).to be true
        expect(order.reload.status).to eq "ordered"
      end

      it "受取済 → キャンセル済に変えられる" do
        order = create(:order, status: "received")

        expect(order.change_status("canceled")).to be true
        expect(order.reload.status).to eq "canceled"
      end

      it "キャンセル済にしても、合計金額（1,296）は書き換えない" do
        order = create(:order, quantity: 2, unit_price: 600, total_price: 1_296, status: "ordered")

        order.change_status("canceled")

        expect(order.reload).to have_attributes(status: "canceled", total_price: 1_296)
      end

      it "提供数上限 1 を超えて注文が入っている献立（注文済 3個）でも、注文済 → 受取済に変えられる" do
        daily_menu = create(:daily_menu, capacity: 1)
        order = create(:order, daily_menu: daily_menu, quantity: 3, status: "ordered")

        expect(order.change_status("received")).to be true
        expect(order.reload.status).to eq "received"
      end

      it "いまと同じステータス（注文済 → 注文済）でも、true を返す" do
        order = create(:order, status: "ordered")

        expect(order.change_status("ordered")).to be true
        expect(order.reload.status).to eq "ordered"
      end

      it "評価が付いた受取済の注文も、キャンセル済に変えられ、評価は残る" do
        order = create(:order, status: "received")
        review = create(:review, order: order)

        expect(order.change_status("canceled")).to be true
        expect(order.reload.status).to eq "canceled"
        expect(Review.exists?(review.id)).to be true
      end

      it "キャンセル済 → キャンセル済は、残数 0 でも通る" do
        daily_menu = create(:daily_menu, capacity: 1)
        create(:order, daily_menu: daily_menu, quantity: 1)
        order = create(:order, daily_menu: daily_menu, quantity: 2, status: "canceled")

        expect(order.change_status("canceled")).to be true
        expect(order.errors).to be_empty
      end
    end

    describe "キャンセル済から戻すときの残数（手動注文）" do
      it "残数 1（提供数上限 3・ほかの注文 2個）で、2個の注文は注文済に戻せず、false を返し、キャンセル済のまま" do
        daily_menu = create(:daily_menu, capacity: 3)
        create(:order, daily_menu: daily_menu, quantity: 2)
        order = create(:order, daily_menu: daily_menu, quantity: 2, status: "canceled")

        expect(order.change_status("ordered")).to be false
        expect(order.errors.full_messages).to eq [
          "残数が足りないため、キャンセル済から戻せません（残り1個、この注文は2個）。" \
          "日別献立の提供数上限を増やしてから、変更してください"
        ]
        expect(order.reload.status).to eq "canceled"
      end

      it "残数 2（提供数上限 4・ほかの注文 2個）で、2個の注文は注文済に戻せる（残数ちょうど）" do
        daily_menu = create(:daily_menu, capacity: 4)
        create(:order, daily_menu: daily_menu, quantity: 2)
        order = create(:order, daily_menu: daily_menu, quantity: 2, status: "canceled")

        expect(order.change_status("ordered")).to be true
        expect(order.reload.status).to eq "ordered"
      end

      it "残数 1 で、2個の注文は受取済にも戻せない" do
        daily_menu = create(:daily_menu, capacity: 3)
        create(:order, daily_menu: daily_menu, quantity: 2)
        order = create(:order, daily_menu: daily_menu, quantity: 2, status: "canceled")

        expect(order.change_status("received")).to be false
        expect(order.errors).to be_of_kind(:base, :restore_exceeds_remaining)
        expect(order.reload.status).to eq "canceled"
      end

      it "ほかのキャンセル済の注文（3個）は、残数に数えない（提供数上限 2 で、2個の注文を戻せる）" do
        daily_menu = create(:daily_menu, capacity: 2)
        create(:order, daily_menu: daily_menu, quantity: 3, status: "canceled")
        order = create(:order, daily_menu: daily_menu, quantity: 2, status: "canceled")

        expect(order.change_status("ordered")).to be true
      end
    end

    describe "キャンセル済から戻すときの残数（定期注文由来）" do
      it "残数 0（提供数上限 1・ほかの注文 1個）でも、注文済に戻せる" do
        daily_menu = create(:daily_menu, capacity: 1)
        create(:order, daily_menu: daily_menu, quantity: 1)
        order = create(:order, daily_menu: daily_menu, subscription: create(:subscription), quantity: 2,
                               status: "canceled")

        expect(order.change_status("ordered")).to be true
        expect(order.reload.status).to eq "ordered"
      end
    end

    describe "キャンセル済から戻すときの、同じ提供日の合計3個まで" do
      it "同じ提供日に別の弁当の注文が 2個あると、2個の手動注文は戻せない（合計 4個）" do
        user = create(:user)
        other_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3),
                                         bento: create(:bento, bento_type: "western"))
        create(:order, user: user, daily_menu: other_menu, quantity: 2)
        order = create(:order, user: user, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)),
                               quantity: 2, status: "canceled")

        expect(order.change_status("ordered")).to be false
        expect(order.errors.full_messages).to eq [
          "この利用者の同じ提供日の注文が、合計3個を超えるため、キャンセル済から戻せません（ほかの注文の合計2個、この注文は2個）"
        ]
        expect(order.reload.status).to eq "canceled"
      end

      it "同じ提供日に別の注文が 2個あっても、1個の手動注文は戻せる（合計 3個ちょうど）" do
        user = create(:user)
        other_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3),
                                         bento: create(:bento, bento_type: "western"))
        create(:order, user: user, daily_menu: other_menu, quantity: 2)
        order = create(:order, user: user, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)),
                               quantity: 1, status: "canceled")

        expect(order.change_status("ordered")).to be true
      end

      it "定期注文由来の注文も、合計が 3個ちょうどなら戻せる" do
        user = create(:user)
        other_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3),
                                         bento: create(:bento, bento_type: "western"))
        create(:order, user: user, daily_menu: other_menu, quantity: 2)
        order = create(:order, user: user, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)),
                               subscription: create(:subscription, user: user), quantity: 1, status: "canceled")

        expect(order.change_status("ordered")).to be true
      end

      it "定期注文由来の注文も、合計が 4個になるなら戻せない" do
        user = create(:user)
        other_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3),
                                         bento: create(:bento, bento_type: "western"))
        create(:order, user: user, daily_menu: other_menu, quantity: 2)
        order = create(:order, user: user, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)),
                               subscription: create(:subscription, user: user), quantity: 2, status: "canceled")

        expect(order.change_status("ordered")).to be false
        expect(order.errors).to be_of_kind(:base, :restore_exceeds_daily_limit)
      end

      it "別の提供日（12/4）の注文 3個と、ほかの利用者の同じ提供日の注文 3個は、合計に数えない" do
        user = create(:user)
        create(:order, user: user, quantity: 3,
                       daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 4)))
        create(:order, quantity: 3,
                       daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3),
                                                       bento: create(:bento, bento_type: "western")))
        order = create(:order, user: user, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)),
                               quantity: 3, status: "canceled")

        expect(order.change_status("ordered")).to be true
      end

      it "残数も合計3個も足りないときは、理由を2つとも返す" do
        user = create(:user)
        daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), capacity: 1)
        other_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3),
                                         bento: create(:bento, bento_type: "western"))
        create(:order, user: user, daily_menu: other_menu, quantity: 2)
        order = create(:order, user: user, daily_menu: daily_menu, quantity: 2, status: "canceled")

        expect(order.change_status("ordered")).to be false
        expect(order.errors).to be_of_kind(:base, :restore_exceeds_remaining)
        expect(order.errors).to be_of_kind(:base, :restore_exceeds_daily_limit)
      end
    end

    describe "ステータスの値" do
      it "3つ以外の値（shipped）は断り、false を返し、DB のステータスは変わらない" do
        order = create(:order, status: "ordered")

        expect(order.change_status("shipped")).to be false
        expect(order.errors).to be_of_kind(:status, :inclusion)
        expect(order.reload.status).to eq "ordered"
      end

      it "キャンセル済の注文に3つ以外の値を渡したときは、残数の理由を足さない" do
        daily_menu = create(:daily_menu, capacity: 0)
        order = create(:order, daily_menu: daily_menu, quantity: 1, status: "canceled")

        expect(order.change_status("shipped")).to be false
        expect(order.errors.attribute_names).to eq [:status]
      end
    end

    it "別の画面で利用者がキャンセルしたあと（手元の注文は注文済のまま）に受取済へ変えるときも、残数を確かめる" do
      daily_menu = create(:daily_menu, capacity: 2)
      order = create(:order, daily_menu: daily_menu, quantity: 2, status: "ordered")
      # 管理者が詳細を開いたあとに、利用者がキャンセルし、空いた枠に別の注文が入った
      described_class.find(order.id).update!(status: "canceled")
      create(:order, daily_menu: daily_menu, quantity: 2)

      expect(order.change_status("received")).to be false
      expect(order.errors).to be_of_kind(:base, :restore_exceeds_remaining)
      expect(order.reload.status).to eq "canceled"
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

  describe "注文履歴の順（in_history_order）" do
    it "提供日の新しい順に並ぶ（注文した順ではない）" do
      december_third = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 3)))
      december_seventh = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 7)))
      december_first = create(:order, daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 1)))

      expect(described_class.in_history_order).to eq [december_seventh, december_third, december_first]
    end

    it "同じ提供日の注文は、あとから注文したほうが先に並ぶ" do
      daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3))
      first = create(:order, daily_menu: daily_menu)
      second = create(:order, daily_menu: daily_menu)

      expect(described_class.in_history_order).to eq [second, first]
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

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
      expect(daily_menu.errors.full_messages).to eq ["同じ弁当タイプの献立が、この提供日にすでに登録されています"]
    end

    it "同じ提供日に、同じ弁当の献立は保存できない" do
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese")
      create(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 8))

      daily_menu = build(:daily_menu, bento: salmon, served_on: Date.new(2026, 12, 8))

      expect(daily_menu).not_to be_valid
      expect(daily_menu.errors.full_messages).to eq ["同じ弁当タイプの献立が、この提供日にすでに登録されています"]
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
      expect(daily_menu.errors.full_messages).to eq ["同じ弁当タイプの献立が、この提供日にすでに登録されています"]
    end
  end

  describe "注文がある献立の提供日・弁当の変更" do
    it "注文がある献立は、提供日を変えると保存できない" do
      daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 8))
      create(:order, daily_menu: daily_menu)

      daily_menu.served_on = Date.new(2026, 12, 9)

      expect(daily_menu).not_to be_valid
      expect(daily_menu.errors.full_messages_for(:served_on)).to eq ["注文があるため、提供日は変更できません"]
      expect(daily_menu.errors.count).to eq 1
    end

    it "注文がある献立は、弁当を差し替えると保存できない" do
      salmon = create(:bento, name: "鮭の塩焼き弁当", bento_type: "japanese")
      hamburg = create(:bento, name: "デミグラスハンバーグ弁当", bento_type: "western")
      daily_menu = create(:daily_menu, bento: salmon)
      create(:order, daily_menu: daily_menu)

      daily_menu.bento = hamburg

      expect(daily_menu).not_to be_valid
      expect(daily_menu.errors.full_messages_for(:bento)).to eq ["注文があるため、弁当は変更できません"]
      expect(daily_menu.errors.count).to eq 1
    end

    it "キャンセル済みの注文だけでも、提供日と弁当は変えられない" do
      daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 8))
      create(:order, daily_menu: daily_menu, status: "canceled")

      daily_menu.served_on = Date.new(2026, 12, 9)
      daily_menu.bento = create(:bento, bento_type: "western")

      expect(daily_menu).not_to be_valid
      expect(daily_menu.errors.full_messages).to eq %w[注文があるため、提供日は変更できません 注文があるため、弁当は変更できません]
    end

    it "注文が無い献立は、提供日と弁当を変えられる" do
      daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 8))

      daily_menu.served_on = Date.new(2026, 12, 9)
      daily_menu.bento = create(:bento, bento_type: "western")

      expect(daily_menu).to be_valid
    end

    it "注文がある献立でも、提供数上限だけなら変えられる" do
      daily_menu = create(:daily_menu, capacity: 10)
      create(:order, daily_menu: daily_menu)

      daily_menu.capacity = 20

      expect(daily_menu).to be_valid
    end

    it "ほかの献立に注文があっても、この献立の提供日は変えられる" do
      daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 8))
      other_menu = create(:daily_menu, served_on: Date.new(2026, 12, 10))
      create(:order, daily_menu: other_menu)

      daily_menu.served_on = Date.new(2026, 12, 9)

      expect(daily_menu).to be_valid
    end
  end

  describe "手動注文の個数の合計（manual_ordered_quantity）" do
    it "キャンセル済みと定期注文由来を除いて足す（注文済 2 ＋ 受取済 1 ＝ 3。キャンセル済 3 と定期注文由来 2 は足さない）" do
      daily_menu = create(:daily_menu, capacity: 10)
      create(:order, daily_menu: daily_menu, status: "ordered", quantity: 2)
      create(:order, daily_menu: daily_menu, status: "received", quantity: 1)
      create(:order, daily_menu: daily_menu, status: "canceled", quantity: 3)
      create(:order, daily_menu: daily_menu, subscription: create(:subscription), quantity: 2)

      expect(daily_menu.manual_ordered_quantity).to eq 3
    end
  end

  describe "提供数上限の変更と、受け付けた手動注文" do
    it "手動注文の合計（2個＋3個＝5個）とちょうど同じ 5 にはできる" do
      daily_menu = create(:daily_menu, capacity: 10)
      create(:order, daily_menu: daily_menu, quantity: 2)
      create(:order, daily_menu: daily_menu, quantity: 3)

      daily_menu.capacity = 5

      expect(daily_menu).to be_valid
    end

    it "手動注文の合計（2個＋3個＝5個）より1つ小さい 4 にはできない" do
      daily_menu = create(:daily_menu, capacity: 10)
      create(:order, daily_menu: daily_menu, quantity: 2)
      create(:order, daily_menu: daily_menu, quantity: 3)

      daily_menu.capacity = 4

      expect(daily_menu).not_to be_valid
      expect(daily_menu.errors.full_messages).to eq ["提供数上限は、受け付けた手動注文の合計（5個）以上にしてください"]
    end

    it "キャンセル済みの手動注文は数えない（注文済 2個とキャンセル済 3個なら、2 にできて、1 にはできない）" do
      daily_menu = create(:daily_menu, capacity: 10)
      create(:order, daily_menu: daily_menu, quantity: 2)
      create(:order, daily_menu: daily_menu, quantity: 3, status: "canceled")

      daily_menu.capacity = 2
      expect(daily_menu).to be_valid

      daily_menu.capacity = 1
      expect(daily_menu).not_to be_valid
      expect(daily_menu.errors.full_messages).to eq ["提供数上限は、受け付けた手動注文の合計（2個）以上にしてください"]
    end

    it "受取済の手動注文は数える（受取済 2個なら、1 にはできない）" do
      daily_menu = create(:daily_menu, capacity: 10)
      create(:order, daily_menu: daily_menu, quantity: 2, status: "received")

      daily_menu.capacity = 1

      expect(daily_menu).not_to be_valid
      expect(daily_menu.errors.full_messages).to eq ["提供数上限は、受け付けた手動注文の合計（2個）以上にしてください"]
    end

    it "定期注文由来の注文は数えない（手動 2個と定期注文由来 3個なら、2 にできて、1 にはできない）" do
      daily_menu = create(:daily_menu, capacity: 10)
      create(:order, daily_menu: daily_menu, quantity: 2)
      create(:order, daily_menu: daily_menu, quantity: 3, subscription: create(:subscription))

      daily_menu.capacity = 2
      expect(daily_menu).to be_valid

      daily_menu.capacity = 1
      expect(daily_menu).not_to be_valid
      expect(daily_menu.errors.full_messages).to eq ["提供数上限は、受け付けた手動注文の合計（2個）以上にしてください"]
    end

    it "定期注文由来の注文が上限を超えている献立（上限 2 に定期注文由来 3個）でも、提供数上限を変えられる" do
      daily_menu = create(:daily_menu, capacity: 2)
      create(:order, daily_menu: daily_menu, quantity: 3, subscription: create(:subscription))

      daily_menu.capacity = 0

      expect(daily_menu).to be_valid
    end

    it "ほかの献立の手動注文は数えない" do
      daily_menu = create(:daily_menu, capacity: 10, served_on: Date.new(2026, 12, 8))
      other_menu = create(:daily_menu, capacity: 10, served_on: Date.new(2026, 12, 9))
      create(:order, daily_menu: other_menu, quantity: 3)

      daily_menu.capacity = 0

      expect(daily_menu).to be_valid
    end

    # 比べるのは、提供数上限を変えるときだけ。もう下回っている献立（同時の操作で起こりうる）の保存までは止めない
    it "提供数上限を変えなければ、手動注文の合計（3個）を下回っている献立（上限 1）も検証を通る" do
      daily_menu = create(:daily_menu, capacity: 1)
      create(:order, daily_menu: daily_menu, quantity: 3)

      expect(daily_menu).to be_valid
    end

    it "提供数上限が範囲の外（-1）のときは、範囲の理由だけを出す（手動注文の合計 2個とは比べない）" do
      daily_menu = create(:daily_menu, capacity: 10)
      create(:order, daily_menu: daily_menu, quantity: 2)

      daily_menu.capacity = -1

      expect(daily_menu).not_to be_valid
      expect(daily_menu.errors.full_messages).to eq ["提供数上限は0以上の値にしてください"]
      expect(daily_menu.errors.count).to eq 1
    end

    it "提供数上限が空のときは、必須の理由だけを出す" do
      daily_menu = create(:daily_menu, capacity: 10)
      create(:order, daily_menu: daily_menu, quantity: 2)

      daily_menu.capacity = ""

      expect(daily_menu).not_to be_valid
      expect(daily_menu.errors.full_messages).to eq ["提供数上限を入力してください"]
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

  describe "残数" do
    it "提供数上限から、キャンセル済みを除く注文の個数の合計を引く（上限 10 − 注文済 3 − 受取済 2 ＝ 5。キャンセル済 3 は引かない）" do
      daily_menu = create(:daily_menu, capacity: 10)
      create(:order, daily_menu: daily_menu, status: "ordered", quantity: 3)
      create(:order, daily_menu: daily_menu, status: "received", quantity: 2)
      create(:order, daily_menu: daily_menu, status: "canceled", quantity: 3)

      expect(daily_menu.ordered_quantity).to eq 5
      expect(daily_menu.remaining_quantity).to eq 5
    end

    it "定期注文由来の注文も数え、上限を超えていたら 0 にする（上限 5 に 3個＋3個＋1個 → −2 ではなく 0）" do
      daily_menu = create(:daily_menu, capacity: 5)
      create(:order, daily_menu: daily_menu, subscription: create(:subscription), quantity: 3)
      create(:order, daily_menu: daily_menu, subscription: create(:subscription), quantity: 3)
      create(:order, daily_menu: daily_menu, subscription: create(:subscription), quantity: 1)

      expect(daily_menu.ordered_quantity).to eq 7
      expect(daily_menu.remaining_quantity).to eq 0
    end

    it "注文が無ければ、提供数上限と同じ" do
      daily_menu = create(:daily_menu, capacity: 10)

      expect(daily_menu.remaining_quantity).to eq 10
    end

    it "ほかの日別献立の注文は数えない" do
      daily_menu = create(:daily_menu, capacity: 10, served_on: Date.new(2026, 12, 7))
      other_menu = create(:daily_menu, capacity: 10, served_on: Date.new(2026, 12, 8))
      create(:order, daily_menu: daily_menu, quantity: 1)
      create(:order, daily_menu: other_menu, quantity: 3)

      expect(daily_menu.remaining_quantity).to eq 9
    end

    it "キャンセル済みを除く注文を先読みした献立でも、同じ値になる（上限 10 − 注文済 3 ＝ 7）" do
      daily_menu = create(:daily_menu, capacity: 10)
      create(:order, daily_menu: daily_menu, status: "ordered", quantity: 3)
      create(:order, daily_menu: daily_menu, status: "canceled", quantity: 2)

      preloaded = described_class.preload(:not_canceled_orders).find(daily_menu.id)

      expect(preloaded.remaining_quantity).to eq 7
    end
  end

  describe "ある注文の個数を戻した残数（remaining_quantity_without）" do
    it "上限 5 に、この注文 2個とほかの注文 3個が入っている献立は、残数は 0 だが、この注文を戻すと 2" do
      daily_menu = create(:daily_menu, capacity: 5)
      order = create(:order, daily_menu: daily_menu, quantity: 2)
      create(:order, daily_menu: daily_menu, quantity: 3)

      expect(daily_menu.remaining_quantity).to eq 0
      expect(daily_menu.remaining_quantity_without(order)).to eq 2
    end

    it "上限 5 に、この注文 2個とほかの注文 6個が入っている献立は、この注文を戻しても 0（5 − 6 をマイナスにしない）" do
      daily_menu = create(:daily_menu, capacity: 5)
      order = create(:order, daily_menu: daily_menu, quantity: 2)
      create(:order, daily_menu: daily_menu, quantity: 3, subscription: create(:subscription))
      create(:order, daily_menu: daily_menu, quantity: 3, subscription: create(:subscription))

      expect(daily_menu.remaining_quantity_without(order)).to eq 0
    end

    it "ほかの注文のうち、キャンセル済みは数えず、受取済は数える（上限 10 − 受取済 3 ＝ 7）" do
      daily_menu = create(:daily_menu, capacity: 10)
      order = create(:order, daily_menu: daily_menu, quantity: 2)
      create(:order, daily_menu: daily_menu, quantity: 3, status: "received")
      create(:order, daily_menu: daily_menu, quantity: 1, status: "canceled")

      expect(daily_menu.remaining_quantity_without(order)).to eq 7
    end

    it "この注文の個数を保存の前に 3個へ変えていても、結果は変わらない（上限 5 − ほかの注文 3個 ＝ 2）" do
      daily_menu = create(:daily_menu, capacity: 5)
      order = create(:order, daily_menu: daily_menu, quantity: 2)
      create(:order, daily_menu: daily_menu, quantity: 3)

      order.quantity = 3

      expect(daily_menu.remaining_quantity_without(order)).to eq 2
    end

    it "この注文がキャンセル済みなら、もともと数えていないので、残数と同じ（上限 5 − ほかの注文 3個 ＝ 2）" do
      daily_menu = create(:daily_menu, capacity: 5)
      order = create(:order, daily_menu: daily_menu, quantity: 2, status: "canceled")
      create(:order, daily_menu: daily_menu, quantity: 3)

      expect(daily_menu.remaining_quantity_without(order)).to eq 2
    end
  end

  describe "売り切れ" do
    it "残数が 0 なら売り切れ（上限 3 に 3個）" do
      daily_menu = create(:daily_menu, capacity: 3)
      create(:order, daily_menu: daily_menu, quantity: 3)

      expect(daily_menu).to be_sold_out
    end

    it "残数が 1 なら売り切れではない（上限 3 に 2個）" do
      daily_menu = create(:daily_menu, capacity: 3)
      create(:order, daily_menu: daily_menu, quantity: 2)

      expect(daily_menu).not_to be_sold_out
    end
  end

  describe "注文を受け付ける提供日" do
    it "当日の 10:00:00 ちょうどは、当日〜14日先の15日（12/3〜12/17）" do
      dates = described_class.orderable_dates(Time.zone.local(2026, 12, 3, 10, 0, 0))

      expect(dates.to_a).to eq (Date.new(2026, 12, 3)..Date.new(2026, 12, 17)).to_a
      expect(dates.count).to eq 15
    end

    it "当日の 10:00:01 は、当日を外した翌日〜14日先の14日（12/4〜12/17）" do
      dates = described_class.orderable_dates(Time.zone.local(2026, 12, 3, 10, 0, 1))

      expect(dates.to_a).to eq (Date.new(2026, 12, 4)..Date.new(2026, 12, 17)).to_a
      expect(dates.count).to eq 14
    end

    it "10:00:00 台の秒未満（10:00:00.999）は、10:00:00 と同じく当日を入れる" do
      dates = described_class.orderable_dates(Time.zone.local(2026, 12, 3, 10, 0, 0.999))

      expect(dates.first).to eq Date.new(2026, 12, 3)
    end

    it "日付が変わる直前（日本時間 12/2 23:59:59）は、12/2 を基準にする（締切後なので 12/3〜12/16）" do
      dates = described_class.orderable_dates(Time.zone.local(2026, 12, 2, 23, 59, 59))

      expect(dates.to_a).to eq (Date.new(2026, 12, 3)..Date.new(2026, 12, 16)).to_a
    end

    it "日付が変わった直後（日本時間 12/3 0:00:00）は、12/3 を基準にする（12/3〜12/17）" do
      dates = described_class.orderable_dates(Time.zone.local(2026, 12, 3, 0, 0, 0))

      expect(dates.to_a).to eq (Date.new(2026, 12, 3)..Date.new(2026, 12, 17)).to_a
    end

    it "UTC の時刻を渡しても、日本時間の日付で決める（UTC 12/2 15:00 は、日本時間 12/3 0:00）" do
      dates = described_class.orderable_dates(Time.utc(2026, 12, 2, 15, 0, 0))

      expect(dates.to_a).to eq (Date.new(2026, 12, 3)..Date.new(2026, 12, 17)).to_a
    end
  end

  describe "注文を受け付けるかどうか（orderable?）" do
    it "提供日 12/3 の献立は、当日の 10:00:00 ちょうどは受け付け、10:00:01 は受け付けない" do
      daily_menu = build(:daily_menu, served_on: Date.new(2026, 12, 3))

      expect(daily_menu.orderable?(Time.zone.local(2026, 12, 3, 10, 0, 0))).to be true
      expect(daily_menu.orderable?(Time.zone.local(2026, 12, 3, 10, 0, 1))).to be false
    end

    it "12/3 の 9:00 には、14日先（12/17）の献立は受け付け、15日先（12/18）と昨日（12/2）の献立は受け付けない" do
      at = Time.zone.local(2026, 12, 3, 9, 0, 0)

      expect(build(:daily_menu, served_on: Date.new(2026, 12, 17)).orderable?(at)).to be true
      expect(build(:daily_menu, served_on: Date.new(2026, 12, 18)).orderable?(at)).to be false
      expect(build(:daily_menu, served_on: Date.new(2026, 12, 2)).orderable?(at)).to be false
    end

    # 売り切れは、キャンセルが出れば注文できるので、受け付ける献立のまま
    it "売り切れ（提供数上限 0）でも、提供日が範囲の中なら受け付ける" do
      daily_menu = build(:daily_menu, served_on: Date.new(2026, 12, 3), capacity: 0)

      expect(daily_menu.orderable?(Time.zone.local(2026, 12, 3, 9, 0, 0))).to be true
    end
  end

  describe "締切の日時" do
    it "提供日 12/8 の献立は、2026/12/08 10:00:00（日本時間）" do
      daily_menu = build(:daily_menu, served_on: Date.new(2026, 12, 8))

      expect(daily_menu.order_deadline).to eq Time.zone.local(2026, 12, 8, 10, 0, 0)
      expect(daily_menu.order_deadline.zone).to eq "JST"
    end
  end

  describe "利用者の画面に出す献立" do
    it "当日（10:00:00 ちょうど）と14日先の献立は入り、昨日と15日先の献立は入らない" do
      create(:daily_menu, served_on: Date.new(2026, 12, 2))
      today = create(:daily_menu, served_on: Date.new(2026, 12, 3))
      last_day = create(:daily_menu, served_on: Date.new(2026, 12, 17))
      create(:daily_menu, served_on: Date.new(2026, 12, 18))

      listed = described_class.listed(Time.zone.local(2026, 12, 3, 10, 0, 0))

      expect(listed).to contain_exactly(today, last_day)
    end

    it "10:00:01 を過ぎた当日の献立は入らない（翌日の献立は入る）" do
      create(:daily_menu, served_on: Date.new(2026, 12, 3))
      tomorrow = create(:daily_menu, served_on: Date.new(2026, 12, 4))

      listed = described_class.listed(Time.zone.local(2026, 12, 3, 10, 0, 1))

      expect(listed).to contain_exactly(tomorrow)
    end

    it "非販売の弁当の献立は入らない（販売中の弁当の献立は入る）" do
      for_sale = create(:daily_menu, served_on: Date.new(2026, 12, 3), bento: create(:bento, bento_type: "japanese"))
      create(:daily_menu, served_on: Date.new(2026, 12, 3),
                          bento: create(:bento, bento_type: "western", for_sale: false))

      listed = described_class.listed(Time.zone.local(2026, 12, 3, 9, 0, 0))

      expect(listed).to contain_exactly(for_sale)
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

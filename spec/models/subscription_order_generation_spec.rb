require "rails_helper"

# 2026/12/7 は月曜日。factory の定期注文設定は月曜・和食・1個、日別献立は 12/7 の和食の弁当
RSpec.describe SubscriptionOrderGeneration do
  def monday_morning
    Time.zone.local(2026, 12, 7, 9, 0, 0)
  end

  describe "対象日（課題の 3-3）" do
    it "当日は、10:00:00 ちょうどまでは指定できる" do
      generation = described_class.new(target_date: "2026-12-07")

      expect(generation.generate(at: Time.zone.local(2026, 12, 7, 10, 0, 0))).to be true
    end

    it "当日は、10:00:01 を過ぎると指定できない" do
      create(:daily_menu, served_on: Date.new(2026, 12, 7))
      create(:subscription, day_of_week: 1)
      generation = described_class.new(target_date: "2026-12-07")

      expect(generation.generate(at: Time.zone.local(2026, 12, 7, 10, 0, 1))).to be false
      expect(generation.errors.full_messages).to eq ["本日分は 10:00 を過ぎたため、指定できません"]
      expect(Order.count).to eq 0
    end

    it "14日先は指定できて、15日先は指定できない" do
      in_range = described_class.new(target_date: "2026-12-21")
      too_far = described_class.new(target_date: "2026-12-22")

      expect(in_range.generate(at: monday_morning)).to be true
      expect(too_far.generate(at: monday_morning)).to be false
      expect(too_far.errors.full_messages).to eq ["対象日は、当日〜14日先の日付を指定してください"]
    end

    it "過去の日付は指定できない" do
      generation = described_class.new(target_date: "2026-12-06")

      expect(generation.generate(at: monday_morning)).to be false
      expect(generation.errors.full_messages).to eq ["対象日は、当日〜14日先の日付を指定してください"]
    end

    it "空・存在しない日付は指定できない" do
      blank = described_class.new(target_date: "")
      impossible = described_class.new(target_date: "2026-02-30")

      expect(blank.generate(at: monday_morning)).to be false
      expect(blank.errors.full_messages).to eq ["対象日を入力してください"]
      expect(impossible.generate(at: monday_morning)).to be false
    end

    it "土曜は指定できるが、献立と平日の設定があっても何も生成しない" do
      create(:daily_menu, served_on: Date.new(2026, 12, 12))
      create(:subscription, day_of_week: 5)
      saturday = described_class.new(target_date: "2026-12-12")

      expect(saturday.generate(at: monday_morning)).to be true
      expect(saturday).to have_attributes(weekend?: true, generated_count: 0, skips: [])
      expect(Order.count).to eq 0
    end

    it "日曜も指定できて、土曜・日曜として扱う。月曜は土曜・日曜として扱わない" do
      sunday = described_class.new(target_date: "2026-12-13")
      monday = described_class.new(target_date: "2026-12-14")

      expect(sunday.generate(at: monday_morning)).to be true
      expect(sunday).to be_weekend
      expect(monday).not_to be_weekend
    end
  end

  describe "生成（課題の 3-3）" do
    it "対象日と同じ曜日の、有効な設定から、注文を1件作る" do
      daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 7))
      subscription = create(:subscription, day_of_week: 1)
      generation = described_class.new(target_date: "2026-12-07")

      expect(generation.generate(at: monday_morning)).to be true
      expect(generation).to have_attributes(generated_count: 1, skips: [])
      expect(Order.sole).to have_attributes(subscription: subscription, daily_menu: daily_menu, status: "ordered")
    end

    it "別の曜日の設定と、停止中の設定は対象にしない（スキップにも数えない）" do
      create(:daily_menu, served_on: Date.new(2026, 12, 7))
      create(:subscription, day_of_week: 2)
      create(:subscription, day_of_week: 1, active: false)
      generation = described_class.new(target_date: "2026-12-07")
      generation.generate(at: monday_morning)

      expect(generation.generated_count).to eq 0
      expect(generation.skips).to be_empty
      expect(Order.count).to eq 0
    end

    it "残数が 0 の献立にも生成する（上限 5 に 5個の注文 ＋ 2個の設定。残数は 0 のまま）" do
      daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 7), capacity: 5)
      create(:order, daily_menu: daily_menu, quantity: 3)
      create(:order, daily_menu: daily_menu, quantity: 2)
      create(:subscription, day_of_week: 1, quantity: 2)
      generation = described_class.new(target_date: "2026-12-07")
      generation.generate(at: monday_morning)

      expect(generation.generated_count).to eq 1
      expect(daily_menu.reload.ordered_quantity).to eq 7
      expect(daily_menu.remaining_quantity).to eq 0
    end

    it "スキップした設定は、利用者名と理由つきで、設定を作った順に返す" do
      create(:subscription, day_of_week: 1, user: create(:user, name: "佐藤 花子"))
      create(:subscription, day_of_week: 1, user: create(:user, name: "鈴木 一郎"))
      generation = described_class.new(target_date: "2026-12-07")
      generation.generate(at: monday_morning)

      expect(generation.generated_count).to eq 0
      expect(generation.skips.map(&:user_name)).to eq ["佐藤 花子", "鈴木 一郎"]
      expect(generation.skips.map(&:reason)).to eq %i[no_daily_menu no_daily_menu]
    end

    it "スキップは設定1件ごとに決まる（Aの設定がスキップされても、Bの設定は生成する）" do
      create(:daily_menu, served_on: Date.new(2026, 12, 7))
      create(:subscription, day_of_week: 1, user: create(:user, name: "A"), bento_type: "chinese")
      b_subscription = create(:subscription, day_of_week: 1, user: create(:user, name: "B"))
      generation = described_class.new(target_date: "2026-12-07")
      generation.generate(at: monday_morning)

      expect(generation.generated_count).to eq 1
      expect(generation.skips.map(&:user_name)).to eq ["A"]
      expect(Order.sole.subscription).to eq b_subscription
    end
  end

  describe "二重生成（課題の 3-3）" do
    it "同じ対象日で2回実行しても、注文は1件のまま。2回目は「生成済み」でスキップする" do
      create(:daily_menu, served_on: Date.new(2026, 12, 7))
      create(:subscription, day_of_week: 1)
      described_class.new(target_date: "2026-12-07").generate(at: monday_morning)
      second = described_class.new(target_date: "2026-12-07")
      second.generate(at: monday_morning)

      expect(second.generated_count).to eq 0
      expect(second.skips.map(&:reason)).to eq [:already_generated]
      expect(Order.count).to eq 1
    end

    it "生成した注文がキャンセル済みになったあとで実行しても、作り直さない" do
      create(:daily_menu, served_on: Date.new(2026, 12, 7))
      create(:subscription, day_of_week: 1)
      described_class.new(target_date: "2026-12-07").generate(at: monday_morning)
      Order.sole.update!(status: "canceled")
      second = described_class.new(target_date: "2026-12-07")
      second.generate(at: monday_morning)

      expect(second.skips.map(&:reason)).to eq [:already_generated]
      expect(Order.count).to eq 1
    end

    it "次の週の同じ曜日には、もう一度生成する" do
      create(:daily_menu, served_on: Date.new(2026, 12, 7))
      create(:daily_menu, served_on: Date.new(2026, 12, 14))
      create(:subscription, day_of_week: 1)
      described_class.new(target_date: "2026-12-07").generate(at: monday_morning)
      next_week = described_class.new(target_date: "2026-12-14")
      next_week.generate(at: monday_morning)

      expect(next_week.generated_count).to eq 1
      expect(Order.count).to eq 2
    end
  end

  describe "生成のあと（課題の 3-3）" do
    it "設定を変更・停止しても、生成済みの注文は変わらない" do
      create(:daily_menu, served_on: Date.new(2026, 12, 7))
      subscription = create(:subscription, day_of_week: 1, quantity: 1, delivery_address: "渋谷区神南1-2-3")
      described_class.new(target_date: "2026-12-07").generate(at: monday_morning)
      subscription.update!(quantity: 3, delivery_address: "渋谷区宇田川町2-1", active: false)

      expect(Order.sole).to have_attributes(quantity: 1, delivery_address: "渋谷区神南1-2-3", status: "ordered")
    end
  end
end

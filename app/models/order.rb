class Order < ApplicationRecord
  # 個数（QUANTITIES）と配達先住所の決まりは、定期注文設定と共通
  include DeliveryDetails

  belongs_to :user
  belongs_to :daily_menu
  belongs_to :delivery_area
  # 値があれば定期注文由来、nil なら手動注文
  belongs_to :subscription, optional: true
  has_one :review, dependent: :restrict_with_error

  # validate: true が無いと、3つ以外の値を代入した時点で例外（ArgumentError）になり、入力エラーとして返せない
  enum :status, { ordered: "ordered", received: "received", canceled: "canceled" }, validate: true

  # 1人あたりの、同じ提供日の注文の個数の合計の上限（課題の 3-5）
  DAILY_QUANTITY_LIMIT = 3

  # 請求は、注文した日ではなく、提供日がその月の注文が対象（課題の 3-6）。date は、その月の中の日付
  scope :served_in_month, ->(date) { joins(:daily_menu).where(daily_menus: { served_on: date.all_month }) }

  scope :served_on, ->(date) { joins(:daily_menu).where(daily_menus: { served_on: date }) }
  # 同じ配達エリアの注文、同じ配達先の注文が続けて並ぶようにする。最後の id は、同じ配達先の中の並びを毎回同じにするため
  scope :in_delivery_order, lambda {
    joins(:delivery_area).order("delivery_areas.postal_code", :delivery_address, :id)
  }

  # 利用者の注文を受け付けるとき（place）だけ確かめる条件。どの保存でも確かめる形にすると、
  # 締切のあとのステータスの変更や、残数を見ない定期注文の生成（課題の 3-3）まで止めてしまう
  with_options on: :placement do
    validate :served_on_must_be_orderable
    validate :bento_must_be_for_sale
    validate :delivery_area_must_be_active
    validate :quantity_must_be_within_limits
  end

  # 入力を渡さないときは、1個を選んだ状態にする
  def self.build_manual(user:, daily_menu:, attributes: { quantity: QUANTITIES.first })
    new(attributes) do |order|
      order.user = user
      order.daily_menu = daily_menu
      order.unit_price = daily_menu.bento.price
      # 割引は定期注文由来の注文だけ（課題の 3-4）
      order.unit_discount = 0
    end
  end

  def use_latest_delivery
    latest_order = user.orders.order(created_at: :desc, id: :desc).first
    # 直近の注文の配達エリアが無効なら、配達先住所も入れない（先方に確認した）。それより前の注文は見ない
    return if latest_order.nil? || !latest_order.delivery_area.active?

    self.delivery_area = latest_order.delivery_area
    self.delivery_address = latest_order.delivery_address
  end

  # 受け付けたら保存して true、条件に合わなければ保存せずに false を返す（理由は errors に入る）
  def place(at:)
    @placed_at = at

    transaction do
      # 判定の前にロックを取る。取らないと、判定してから保存するまでの間に別の注文が入り、残数や合計3個までを超える
      # 利用者の行は「同じ提供日の合計3個まで」を、日別献立の行は残数を守る
      # 順番は、どの処理でも「利用者 → 日別献立」にそろえる。逆の順で取り合うと、互いを待って止まる
      user.lock!
      daily_menu.lock!
      # 組み立てたあとに弁当の価格が変わっていたら、保存の時点の価格を控える（lock! は弁当も読み直す）
      self.unit_price = daily_menu.bento.price
      self.total_price = total_for(quantity) if quantity_selectable?
      save(context: :placement)
    end
  end

  # 利用者が個数の変更・キャンセルをできるのは、注文済の注文の、締切まで（課題の 1-4・3-1）
  # 非販売の弁当・無効な配達エリア・提供日の範囲は見ない（新しく注文を受け付けるときだけの条件）
  def changeable_by_user?(at)
    ordered? && !deadline_passed?(at)
  end

  # changeable_by_user? が false になる理由を、errors に入れる（true のときは、何も入れない）
  # 検証（validate）にしないのは、検証は引数を取れず、判定に使う時刻を渡せないため
  def add_unchangeable_error(at)
    if !ordered?
      errors.add(:base, :not_ordered)
    elsif deadline_passed?(at)
      errors.add(:base, :change_deadline_passed)
    end
  end

  # キャンセルしたら true、断ったら false を返す（理由は errors に入る）。合計金額は書き換えない（請求から外すのは billed_amount）
  def cancel(at:)
    # 管理者が同時にステータスを変えることがあるので、この注文の行をロックして読み直してから、いまのステータスを確かめる
    with_lock do
      if changeable_by_user?(at)
        update!(status: :canceled)
      else
        add_unchangeable_error(at)
        false
      end
    end
  end

  def subtotal_for(quantity)
    # 割引単価が単価より大きくても、マイナスの金額にしない（課題の 3-4）
    [unit_price - unit_discount, 0].max * quantity
  end

  def total_for(quantity)
    subtotal = subtotal_for(quantity)
    subtotal + ConsumptionTax.amount_for(subtotal)
  end

  # 今の税率で計算し直すと、税率が変わったあとに、小計 ＋ 消費税が保存済みの合計金額と合わなくなる
  def included_tax
    total_price - subtotal_for(quantity)
  end

  # キャンセル済みの注文は請求しない（課題の 3-6）。合計金額は書き換えず、請求の表に出す額だけを 0 にする
  def billed_amount
    canceled? ? 0 : total_price
  end

  private

  # 個数が 1〜3 でないとき（空・0・4 など）は、個数の検証が理由を出す。金額は計算しない
  def quantity_selectable?
    QUANTITIES.cover?(quantity)
  end

  # 締切は、提供日当日の 10:00（課題の 3-1）。境目（10:00:00 ちょうどは締切の前）は、献立一覧と同じ DailyMenu.orderable_dates で決める
  def deadline_passed?(at)
    daily_menu.served_on < DailyMenu.orderable_dates(at).first
  end

  # 締切（課題の 3-1）と、当日〜14日先（3-5）
  def served_on_must_be_orderable
    if deadline_passed?(@placed_at)
      errors.add(:base, :deadline_passed)
    elsif daily_menu.served_on > DailyMenu.orderable_dates(@placed_at).last
      errors.add(:base, :served_on_too_far, days: DailyMenu::ORDERABLE_DAYS_AHEAD)
    end
  end

  def bento_must_be_for_sale
    errors.add(:base, :bento_not_for_sale) unless daily_menu.bento.for_sale?
  end

  # 配達エリアが空のときは、必須の検証が理由を出す
  def delivery_area_must_be_active
    return if delivery_area.nil? || delivery_area.active?

    errors.add(:delivery_area, :inactive)
  end

  def quantity_must_be_within_limits
    # 個数の検証（1〜3 の整数）が理由を出していたら、残数と合計3個までは判定しない
    # 「2.5」は quantity を読むと 2 になるので、値の範囲では見分けられない。DeliveryDetails の個数の検証が
    # 先に走ることに頼って、errors を見る（検証は登録した順に走る。include をクラスの先頭に置いているので、個数の検証が先）
    return if errors.include?(:quantity)

    quantity_must_be_within_remaining
    quantity_must_be_within_daily_limit
  end

  # 残数ちょうどの個数までは注文できる（課題の 3-2）
  def quantity_must_be_within_remaining
    remaining = daily_menu.remaining_quantity
    return if quantity <= remaining

    if remaining.zero?
      errors.add(:quantity, :sold_out)
    else
      errors.add(:quantity, :exceeds_remaining, quantity: quantity, remaining: remaining)
    end
  end

  def quantity_must_be_within_daily_limit
    ordered = user.ordered_quantity_on(daily_menu.served_on)
    orderable = DAILY_QUANTITY_LIMIT - ordered
    return if quantity <= orderable

    if orderable.positive?
      errors.add(:quantity, :exceeds_daily_limit, limit: DAILY_QUANTITY_LIMIT, ordered: ordered, orderable: orderable)
    else
      errors.add(:quantity, :daily_limit_reached, limit: DAILY_QUANTITY_LIMIT, ordered: ordered)
    end
  end
end

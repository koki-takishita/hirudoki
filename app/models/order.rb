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
  # 定期注文由来の注文の、1個あたりの割引額（課題の 3-4）
  SUBSCRIPTION_DISCOUNT = 50

  # 請求は、注文した日ではなく、提供日がその月の注文が対象（課題の 3-6）。date は、その月の中の日付
  scope :served_in_month, ->(date) { joins(:daily_menu).where(daily_menus: { served_on: date.all_month }) }

  scope :served_on, ->(date) { joins(:daily_menu).where(daily_menus: { served_on: date }) }
  # 同じ配達エリアの注文、同じ配達先の注文が続けて並ぶようにする。最後の id は、同じ配達先の中の並びを毎回同じにするため
  scope :in_delivery_order, lambda {
    joins(:delivery_area).order("delivery_areas.postal_code", :delivery_address, :id)
  }
  # 提供日の新しい順。最後の id は、同じ提供日の中で、あとから注文したものを先にするため
  scope :in_history_order, -> { joins(:daily_menu).merge(DailyMenu.order(served_on: :desc)).order(id: :desc) }

  # 利用者の注文を受け付けるとき（place）だけ確かめる条件。どの保存でも確かめる形にすると、
  # 締切のあとのステータスの変更や、残数を見ない定期注文の生成（課題の 3-3）まで止めてしまう
  with_options on: :placement do
    validate :served_on_must_be_orderable
    validate :bento_must_be_for_sale
    validate :delivery_area_must_be_active
    validate :quantity_must_be_within_limits
  end

  # 利用者が個数を変えるとき（change_quantity）だけ確かめる条件。残数と、同じ提供日の合計3個まで（課題の 1-4）
  # 保存するときだけの条件で、理由を個数の欄に出すので、検証にする
  # 締切とステータスは、保存しない場面（注文詳細のボタンの出し分け・個数の変更の画面を開くとき）とキャンセルでも使う判定なので、
  # 検証ではなく述語（changeable_by_user?）にする
  validate :changed_quantity_must_be_within_limits, on: :quantity_change

  # 管理者がステータスを変えるとき（change_status）だけ確かめる条件
  # キャンセル済から注文済・受取済に戻すと、この注文の個数が、残数と同じ提供日の合計に数え直される。そのときだけ確かめる
  validate :restored_quantity_must_be_within_limits, on: :status_change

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

  # 定期注文の生成で作る注文。個数・配達エリア・配達先住所は設定の値を写し、単価と割引単価は、この時点の値を控える
  # （生成のあとで設定や弁当の価格が変わっても、注文は変わらない。課題の 3-3）
  def self.build_from_subscription(subscription, daily_menu)
    new(user: subscription.user, subscription: subscription, daily_menu: daily_menu,
        quantity: subscription.quantity, delivery_area: subscription.delivery_area,
        delivery_address: subscription.delivery_address,
        unit_price: daily_menu.bento.price, unit_discount: SUBSCRIPTION_DISCOUNT) do |order|
      order.total_price = order.total_for(order.quantity)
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

  # 変えたら true、断ったら false を返す
  # 個数の条件（on: :quantity_change）で断ったときは、理由が errors に入る
  # changeable_by_user? が false で断ったときは、個数の条件を判定せず、errors にも何も入れない
  def change_quantity(new_quantity, at:)
    transaction do
      lock_with_user_and_daily_menu
      changeable_by_user?(at) && save_quantity(new_quantity)
    end
  end

  # キャンセルしたら true、断ったら（changeable_by_user? が false）false を返す
  # 合計金額は書き換えない（請求から外すのは billed_amount）
  def cancel(at:)
    # 管理者が同時にステータスを変えることがあるので、この注文の行をロックして読み直してから、いまのステータスを確かめる
    with_lock do
      changeable_by_user?(at) && update!(status: :canceled)
    end
  end

  # 管理者は締切のあとでも変えられる（課題の 2-5 に時刻の条件が無い）ので、時刻を受け取らない
  # 変えたら true、断ったら false を返す（理由は errors に入る）。合計金額は書き換えない
  def change_status(new_status)
    transaction do
      # キャンセル済から戻す変更かどうかは、ロックして読み直したあとのステータスで決まるので、どの変更でも同じロックを取る
      lock_with_user_and_daily_menu
      self.status = new_status
      save(context: :status_change)
    end
  end

  # 評価できるのは、受取済の注文に、1回だけ（課題の 1-4）
  # 提供日・締切・非販売の弁当は見ない
  def reviewable?
    received? && review.nil?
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

  def lock_with_user_and_daily_menu
    # ロックの順番と理由は place と同じ（利用者 → 日別献立）
    user.lock!
    daily_menu.lock!
    # 利用者と管理者が同時に同じ注文を変えることがあるので、この注文の行もロックして読み直してから、いまのステータスを確かめる
    lock!
  end

  # 金額は、注文のときに控えた単価・割引単価で計算し直す。弁当の現在の価格は使わない（課題の 1-4）
  def save_quantity(new_quantity)
    # lock! は、保存していない変更があると例外になるので、個数はロック（lock_with_user_and_daily_menu）のあとに代入する
    self.quantity = new_quantity
    self.total_price = total_for(quantity) if quantity_selectable?
    save(context: :quantity_change)
  end

  def changed_quantity_must_be_within_limits
    # quantity_must_be_within_limits と同じ理由で、個数の検証が理由を出していたら判定しない
    return if errors.include?(:quantity)

    changed_quantity_must_be_within_remaining
    changed_quantity_must_be_within_daily_limit
  end

  # 残数は、変更前のこの注文の個数を戻した上で判定する（課題の 1-4）。個数を変えないとき・減らすときも、同じ式で判定する
  def changed_quantity_must_be_within_remaining
    remaining = daily_menu.remaining_quantity_without(self)
    return if quantity <= remaining

    if remaining.zero?
      errors.add(:quantity, :change_no_remaining)
    else
      errors.add(:quantity, :change_exceeds_remaining, quantity: quantity, remaining: remaining)
    end
  end

  def changed_quantity_must_be_within_daily_limit
    # 同じ提供日の合計から、この注文の変更前の個数を引いてから比べる（課題の 1-4・3-5）
    # この注文は注文済（changeable_by_user? を先に確かめている）なので、合計に必ず入っている。DB にある個数を引けばよい
    # 残数のほう（remaining_quantity_without）は、渡された注文がキャンセル済みでも正しく数えるように、この注文を除いて足している
    others = user.ordered_quantity_on(daily_menu.served_on) - quantity_in_database
    selectable = DAILY_QUANTITY_LIMIT - others
    return if quantity <= selectable

    if selectable.positive?
      errors.add(:quantity, :change_exceeds_daily_limit, limit: DAILY_QUANTITY_LIMIT, others: others,
                                                         selectable: selectable)
    else
      errors.add(:quantity, :change_daily_limit_reached, limit: DAILY_QUANTITY_LIMIT, others: others)
    end
  end

  def restored_quantity_must_be_within_limits
    # 3つ以外の値を渡されたときは、注文済にも受取済にも当たらない（enum の検証が理由を出す）
    restored = status_in_database == "canceled" && (ordered? || received?)
    return unless restored

    restored_quantity_must_be_within_remaining
    restored_quantity_must_be_within_daily_limit
  end

  def restored_quantity_must_be_within_remaining
    # 定期注文由来の注文は、生成のときと同じく、残数を見ない（課題の 3-3）
    return if subscription_id?

    remaining = daily_menu.remaining_quantity
    return if quantity <= remaining

    errors.add(:base, :restore_exceeds_remaining, remaining: remaining, quantity: quantity)
  end

  # 合計3個までは、定期注文由来の注文にも当てる（生成のときも、3個を超える設定はスキップする。課題の 3-3・3-5）
  def restored_quantity_must_be_within_daily_limit
    # この注文は DB ではキャンセル済なので、合計には入っていない
    others = user.ordered_quantity_on(daily_menu.served_on)
    return if others + quantity <= DAILY_QUANTITY_LIMIT

    errors.add(:base, :restore_exceeds_daily_limit, limit: DAILY_QUANTITY_LIMIT, others: others, quantity: quantity)
  end
end

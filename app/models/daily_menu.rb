class DailyMenu < ApplicationRecord
  # 注文と個数の変更は、提供日当日のこの時刻（10:00:00）まで受け付ける（課題の 3-1）
  ORDER_DEADLINE_HOUR = 10
  # 注文できる提供日は、当日からこの日数だけ先まで（課題の 3-5）
  ORDERABLE_DAYS_AHEAD = 14

  belongs_to :bento
  has_many :orders, dependent: :restrict_with_error
  # 一覧で先読みできるように、条件付きの関連にする（先読みした orders に not_canceled を重ねると、献立ごとに問い合わせが出る）
  # 削除を止めるのは上の orders（キャンセル済みの注文があっても削除できない）。こちらの dependent は、同じ向きにそろえているだけ
  has_many :not_canceled_orders, -> { not_canceled }, class_name: "Order", inverse_of: :daily_menu,
                                                      dependent: :restrict_with_error

  # 販売中の弁当の献立。非販売の弁当は、利用者の画面に出さない（課題の 4章）
  scope :for_sale, -> { joins(:bento).where(bentos: { for_sale: true }) }
  # 利用者の画面に出す献立。非販売の弁当の献立と、注文を受け付けない提供日の献立は出さない
  scope :listed, ->(at = Time.current) { for_sale.where(served_on: orderable_dates(at)) }

  validates :served_on, presence: true
  validates :capacity, presence: true
  # 提供数上限は integer のカラムなので、上限が無いと、約21億を超える数字を保存するときに例外になる
  validates :capacity, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: 9_999 },
                       allow_blank: true
  validate :bento_type_must_be_unique_on_served_on
  validate :served_on_and_bento_must_be_unchanged_when_orders_exist, on: :update
  validate :capacity_must_cover_manual_orders, on: :update, if: :capacity_changed?

  # 注文を受け付ける提供日の範囲。当日の締切を過ぎていたら、翌日から
  # 締切は「10:00:00 ちょうどは受け付け、10:00:01 から締切後」なので、秒未満を切り捨ててから比べる
  def self.orderable_dates(at = Time.current)
    # UTC の時刻を渡されても、日本時間の日付で決める
    now = at.in_time_zone.change(usec: 0)
    today = now.to_date
    deadline = today.in_time_zone.change(hour: ORDER_DEADLINE_HOUR)
    first_date = now > deadline ? today.next_day : today

    first_date..(today + ORDERABLE_DAYS_AHEAD)
  end

  # 提供日だけで決める。売り切れは見ない（キャンセルが出れば注文できるため。売り切れは sold_out?）
  def orderable?(at)
    self.class.orderable_dates(at).cover?(served_on)
  end

  # 提供日当日の 10:00:00（日本時間）。この時刻ちょうどまでは受け付ける
  def order_deadline
    served_on.in_time_zone.change(hour: ORDER_DEADLINE_HOUR)
  end

  # 手動注文も、定期注文由来の注文も数える
  def ordered_quantity
    # 先読みした注文をそのまま使えるように、SQL の sum(:quantity) ではなく、読み込んだ注文を足す
    not_canceled_orders.sum(&:quantity)
  end

  # 提供数上限は手動注文の受付枠なので、上限と比べるのは手動注文だけ。定期注文由来の注文（subscription_id がある）は足さない
  def manual_ordered_quantity
    # 提供数上限を変えるときの検証だけが使い、注文を先読みする場面が無いので、DB で足す
    not_canceled_orders.where(subscription_id: nil).sum(:quantity)
  end

  def remaining_quantity
    remaining_after(ordered_quantity)
  end

  # 個数の変更では、変更前のその注文の個数を戻した上で、残数を判定する（課題の 1-4）
  # 戻してから 0 未満を 0 にするので、提供数上限を超えている献立では、戻しても 0 のままのことがある
  def remaining_quantity_without(order)
    # 渡された注文の個数（保存の前に変えていることがある）は使わず、DB にある、この注文のほかの注文を足す
    others_quantity = not_canceled_orders.reject { |other| other == order }.sum(&:quantity)
    remaining_after(others_quantity)
  end

  def sold_out?
    remaining_quantity.zero?
  end

  # キャンセル済みの注文も数える（削除を止める条件と同じ。課題の 3-7）
  def orders_exist?
    orders.exists?
  end

  private

  # 定期注文の生成は提供数上限を超えて注文を作るので、引いた結果が 0 未満になることがある（課題の 3-2）
  def remaining_after(ordered)
    [capacity - ordered, 0].max
  end

  # 同じ提供日に、同じ弁当タイプの献立は1件まで（課題の 2-3）
  # 弁当タイプは弁当のテーブルが持つので、DB の一意制約では表せない
  def bento_type_must_be_unique_on_served_on
    return if bento.nil? || served_on.nil?

    same_type_menus = DailyMenu.joins(:bento).where(served_on: served_on, bentos: { bento_type: bento.bento_type })
    errors.add(:bento, :bento_type_taken) if same_type_menus.where.not(id: id).exists?
  end

  # 注文は、提供日と弁当を見て頼まれたものなので、注文が入ったあとは、どちらも変えない（先方に確認した）
  # 注文に控えた単価も、注文したときの弁当のもの。提供数上限は変えられる
  def served_on_and_bento_must_be_unchanged_when_orders_exist
    return unless served_on_changed? || bento_id_changed?
    return unless orders_exist?

    errors.add(:served_on, :fixed_by_orders) if served_on_changed?
    errors.add(:bento, :fixed_by_orders) if bento_id_changed?
  end

  # 受け付けた手動注文の分は、提供数上限の中に残す。合計とちょうど同じ値にはできる
  # 定期注文由来の注文まで比べると、上限を超えて生成された献立（課題の 3-3）の提供数上限を変えられなくなる
  def capacity_must_cover_manual_orders
    # 空・小数・範囲の外は、提供数上限の検証が理由を出す
    return if capacity.nil? || errors.include?(:capacity)

    quantity = manual_ordered_quantity
    errors.add(:capacity, :below_manual_orders, quantity: quantity) if capacity < quantity
  end
end

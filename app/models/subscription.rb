class Subscription < ApplicationRecord
  include DeliveryDetails

  # 数字は Date#wday と同じ（月=1〜金=5）
  DAYS_OF_WEEK = (1..5)

  belongs_to :user
  belongs_to :delivery_area
  # 設定を消す画面は作らない。コンソールなどで消そうとしても、生成済みの注文を残すために止める
  has_many :orders, dependent: :restrict_with_error

  # validate: true が無いと、4つ以外の値を代入した時点で例外（ArgumentError）になり、入力エラーとして返せない
  enum :bento_type, Bento.bento_types, validate: true

  validates :day_of_week, inclusion: { in: DAYS_OF_WEEK }
  validates :day_of_week, uniqueness: { scope: :user_id }
  validates :active, inclusion: { in: [true, false] }
  validate :delivery_area_must_be_active

  scope :to_generate_on, ->(date) { where(active: true, day_of_week: date.wday) }

  # 同じ提供日に同じ弁当タイプの献立は1件まで（日別献立と弁当の検証）なので、1件に決まる
  def daily_menu_on(date)
    DailyMenu.for_sale.where(served_on: date, bentos: { bento_type: bento_type }).order(:id).first
  end

  # 生成済みを最初に確かめる。あとにすると、2回目の実行で、1回目に生成した注文を合計に数えて「3個を超える」になる
  # daily_menu は、割り当てる日別献立。生成では、ここで確かめた献立と同じものに注文を作るので、呼ぶ側が読んで渡す
  # （判定と注文の組み立てで別々に読むと、その間に献立が消えたとき、献立なしで組み立てることになる）
  def skip_reason_on(date, daily_menu = daily_menu_on(date))
    # キャンセル済みの注文も「ある」と数える（作り直さない）
    return :already_generated if orders.served_on(date).exists?
    return :no_daily_menu if daily_menu.nil?
    return :delivery_area_inactive unless delivery_area.active?

    # 合計には、キャンセル済みを数えない（手動注文の「同じ提供日は合計3個まで」と同じ数え方）
    :exceeds_daily_limit if user.ordered_quantity_on(date) + quantity > Order::DAILY_QUANTITY_LIMIT
  end

  private

  # 登録のあとで配達エリアが無効になった設定も、有効なエリアを選び直すまで保存できない
  def delivery_area_must_be_active
    return if delivery_area.nil? || delivery_area.active?

    errors.add(:delivery_area, :inactive)
  end
end

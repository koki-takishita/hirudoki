class Subscription < ApplicationRecord
  # 個数（QUANTITIES）と配達先住所の決まりは、注文と共通
  include DeliveryDetails

  # 設定できる曜日。数字は Date#wday と同じ（月=1〜金=5）。土曜・日曜は設定できない
  DAYS_OF_WEEK = (1..5)

  belongs_to :user
  belongs_to :delivery_area
  # 設定を消す画面は作らない。コンソールなどで消そうとしても、生成済みの注文を残すために止める
  has_many :orders, dependent: :restrict_with_error

  # 弁当と同じ4つ。validate: true が無いと、4つ以外の値を代入した時点で例外（ArgumentError）になり、入力エラーとして返せない
  enum :bento_type, Bento.bento_types, validate: true

  validates :day_of_week, inclusion: { in: DAYS_OF_WEEK }
  validates :day_of_week, uniqueness: { scope: :user_id }
  validates :active, inclusion: { in: [true, false] }
  validate :delivery_area_must_be_active

  private

  # 登録のあとで配達エリアが無効になった設定も、有効なエリアを選び直すまで保存できない
  def delivery_area_must_be_active
    return if delivery_area.nil? || delivery_area.active?

    errors.add(:delivery_area, :inactive)
  end
end

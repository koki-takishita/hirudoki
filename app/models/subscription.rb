class Subscription < ApplicationRecord
  # 設定できる曜日。数字は Date#wday と同じ（月=1〜金=5）。土曜・日曜は設定できない
  DAYS_OF_WEEK = (1..5)
  # 設定できる個数
  QUANTITIES = (1..3)

  belongs_to :user
  belongs_to :delivery_area
  # 設定を消す画面は作らない。コンソールなどで消そうとしても、生成済みの注文を残すために止める
  has_many :orders, dependent: :restrict_with_error

  # 弁当と同じ4つ。validate: true が無いと、4つ以外の値を代入した時点で例外（ArgumentError）になり、入力エラーとして返せない
  enum :bento_type, Bento.bento_types, validate: true

  # 前後の空白を取り除く。strip は全角の空白を取り除かないので、[[:space:]] で探す。住所の途中の空白は変えない
  normalizes :delivery_address, with: lambda { |delivery_address|
    delivery_address.gsub(/\A[[:space:]]+|[[:space:]]+\z/, "")
  }

  validates :day_of_week, inclusion: { in: DAYS_OF_WEEK }
  validates :day_of_week, uniqueness: { scope: :user_id }
  validates :quantity, numericality: { only_integer: true, in: QUANTITIES, message: :inclusion }
  validates :delivery_address, presence: true, length: { maximum: 255 }
  validates :active, inclusion: { in: [true, false] }
  validate :delivery_area_must_be_active

  private

  # 登録のあとで配達エリアが無効になった設定も、有効なエリアを選び直すまで保存できない
  def delivery_area_must_be_active
    return if delivery_area.nil? || delivery_area.active?

    errors.add(:delivery_area, :inactive)
  end
end

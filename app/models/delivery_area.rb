class DeliveryArea < ApplicationRecord
  has_many :orders, dependent: :restrict_with_error
  has_many :subscriptions, dependent: :restrict_with_error

  # 直すのは前後の空白だけ（strip と違い、squish は全角の空白も取り除く）。全角の数字やハイフン入りは直さず、検証で入力エラーにする
  normalizes :postal_code, with: ->(postal_code) { postal_code.squish }

  validates :name, presence: true, length: { maximum: 100 }
  validates :postal_code, presence: true
  validates :postal_code, format: { with: /\A\d{7}\z/ }, uniqueness: true, allow_blank: true
  validates :active, inclusion: { in: [true, false] }
end

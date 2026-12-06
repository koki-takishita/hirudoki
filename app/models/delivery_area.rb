class DeliveryArea < ApplicationRecord
  has_many :orders, dependent: :restrict_with_error
  has_many :subscriptions, dependent: :restrict_with_error

  # 全角で打った数字を半角に直し、前後の空白（全角の空白も）を取り除く。ハイフンは取り除かず、検証で入力エラーにする
  normalizes :postal_code, with: ->(postal_code) { postal_code.unicode_normalize(:nfkc).strip }

  validates :name, presence: true, length: { maximum: 100 }
  validates :postal_code, presence: true
  validates :postal_code, format: { with: /\A\d{7}\z/ }, uniqueness: true, allow_blank: true
  validates :active, inclusion: { in: [true, false] }
end

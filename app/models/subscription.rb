class Subscription < ApplicationRecord
  belongs_to :user
  belongs_to :delivery_area
  # 設定をあとで変えても、生成済みの注文は残す（設定の削除は作らない）
  has_many :orders, dependent: :restrict_with_error
end

class Subscription < ApplicationRecord
  belongs_to :user
  belongs_to :delivery_area
  # 設定を消す画面は作らない。コンソールなどで消そうとしても、生成済みの注文を残すために止める
  has_many :orders, dependent: :restrict_with_error
end

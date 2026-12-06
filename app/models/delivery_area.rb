class DeliveryArea < ApplicationRecord
  has_many :orders, dependent: :restrict_with_error
  has_many :subscriptions, dependent: :restrict_with_error
end

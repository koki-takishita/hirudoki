class User < ApplicationRecord
  has_secure_password

  has_many :orders, dependent: :restrict_with_error
  has_many :subscriptions, dependent: :restrict_with_error
end

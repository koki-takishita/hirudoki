class DailyMenu < ApplicationRecord
  belongs_to :bento
  has_many :orders, dependent: :restrict_with_error
end

FactoryBot.define do
  factory :subscription do
    user
    delivery_area
    day_of_week { 1 }
    bento_type { "japanese" }
    quantity { 1 }
    delivery_address { "東京都渋谷区神南1-1-1" }
  end
end

FactoryBot.define do
  factory :delivery_area do
    name { "渋谷区神南一丁目" }
    sequence(:postal_code) { |n| format("%07d", 1_500_000 + n) }
  end
end

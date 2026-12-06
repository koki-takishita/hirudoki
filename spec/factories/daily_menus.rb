FactoryBot.define do
  factory :daily_menu do
    bento
    served_on { Date.new(2026, 12, 7) }
    capacity { 10 }
  end
end

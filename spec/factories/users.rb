FactoryBot.define do
  factory :user do
    name { "山田 太郎" }
    sequence(:email) { |n| "user#{n}@example.com" }
    password { "user-password1" }
    phone_number { "09012345678" }
  end
end

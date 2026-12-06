FactoryBot.define do
  factory :review do
    # 評価を付けられるのは、受取済の注文だけ
    order { association :order, status: "received" }
    rating { 5 }
  end
end

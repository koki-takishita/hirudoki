FactoryBot.define do
  factory :bento do
    name { "鮭の塩焼き弁当" }
    bento_type { "japanese" }
    price { 600 }
    position { 10 }
  end
end

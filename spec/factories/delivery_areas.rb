FactoryBot.define do
  factory :delivery_area do
    name { "渋谷区神南一丁目" }
    # 連番は 9000001 から。spec にベタ書きしている郵便番号（1500041〜1500043・1600023・0600001）と重ならない範囲にする
    # 連番はテスト全体で続くので、1500001 から始めると、41 件目が「1500041」になり、同じ値をベタ書きした例とぶつかる
    sequence(:postal_code) { |n| format("%07d", 9_000_000 + n) }
  end
end

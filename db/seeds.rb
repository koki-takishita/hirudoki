# 何回流しても同じ結果になるように書く（本番では、シードを変えたときだけ手で流す）

# 管理者。画面からは作らないので、ここで用意する。メールアドレスとパスワードは README の「テストアカウント」と同じ
Admin.find_or_create_by!(email: "admin@example.com") do |admin|
  admin.name = "管理者"
  admin.password = "meV>4Eg~v490pddb=CQZ"
end

# 利用者のテストアカウント。メールアドレスとパスワードは README の「テストアカウント」と同じ
test_user = User.find_or_create_by!(email: "user@example.com") do |user|
  user.name = "山田 太郎"
  user.password = "aQkjBkjpXKn8"
  user.phone_number = "09012345678"
end

# 弁当。非販売の1件は、利用者の画面に出ないことを確かめるために入れる。同じ弁当名があれば作らない
# 画像は db/seeds/images に置いたもの。画像の無い弁当にだけ付ける（流し直しても増えず、画面で差し替えた画像を上書きしない）
bentos = [
  { name: "鮭の塩焼き弁当", bento_type: "japanese", price: 600, position: 10, for_sale: true, image: "salmon.jpg",
    description: "脂ののった銀鮭を塩焼きにし、ひじき煮・だし巻き卵・青菜のおひたしを添えました。" },
  { name: "デミグラスハンバーグ弁当", bento_type: "western", price: 680, position: 20, for_sale: true, image: "hamburg.jpg",
    description: "手ごねのハンバーグに、じっくり煮込んだデミグラスソースをかけました。" },
  { name: "油淋鶏と焼売の中華弁当", bento_type: "chinese", price: 650, position: 30, for_sale: true, image: "chinese.jpg",
    description: "香味だれの油淋鶏と、肉焼売・青菜炒めの組み合わせです。" },
  { name: "十六穀米と蒸し鶏のヘルシー弁当", bento_type: "healthy", price: 620, position: 40, for_sale: true,
    image: "healthy.jpg", description: "十六穀米に、蒸し鶏と季節の野菜をたっぷり合わせました。" },
  { name: "ナポリタン弁当", bento_type: "western", price: 580, position: 50, for_sale: false, image: "napolitan.jpg",
    description: "昔ながらのナポリタンに、ポテトサラダを添えました。" }
].map do |attributes|
  image = attributes.delete(:image)
  bento = Bento.find_or_create_by!(name: attributes[:name]) { |new_bento| new_bento.assign_attributes(attributes) }

  unless bento.image.attached?
    # image.attach は、保存に失敗しても例外にしない。失敗に気づけるように update! で付ける
    bento.update!(image: { io: Rails.root.join("db/seeds/images", image).open, filename: image,
                           content_type: "image/jpeg" })
  end

  bento
end

# 配達エリア。無効の1件は、利用者の選択肢に出ないことを確かめるために入れる。同じ郵便番号があれば作らない
[
  { name: "渋谷区神南一丁目", postal_code: "1500041", active: true },
  { name: "渋谷区宇田川町", postal_code: "1500042", active: true },
  { name: "渋谷区道玄坂二丁目", postal_code: "1500043", active: false }
].each do |attributes|
  DeliveryArea.find_or_create_by!(postal_code: attributes[:postal_code]) do |delivery_area|
    delivery_area.assign_attributes(attributes)
  end
end

# 日別献立。翌月の末日まで入れるのは、課題の 3-8「翌月分は前月中に登録しておく」に合わせるため
# 画面で非販売に切り替えた弁当の献立は、足さない
# その提供日に同じ弁当タイプの献立がもうあれば作らない（流し直しても増えず、画面で登録した献立ともぶつからない）
(Date.current..Date.current.next_month.end_of_month).each do |served_on|
  bentos.select(&:for_sale).each do |bento|
    next if DailyMenu.joins(:bento).exists?(served_on: served_on, bentos: { bento_type: bento.bento_type })

    DailyMenu.create!(served_on: served_on, bento: bento, capacity: 20)
  end
end

# 定期注文設定。利用者のテストアカウントに入れる（曜日の数字は、月=1・水=3・金=5）
# 停止中の1件は、定期注文の生成で注文が作られないことを確かめるために入れる
# その曜日の設定がもうあれば作らない（画面で変えた設定を、流し直しで元に戻さない）
# 画面で配達エリアを無効に切り替えたあとは、足さない（無効な配達エリアの設定は保存できない）
delivery_area = DeliveryArea.find_by!(postal_code: "1500041")
if delivery_area.active?
  [
    { day_of_week: 1, bento_type: "japanese", quantity: 1, active: true },
    { day_of_week: 3, bento_type: "healthy", quantity: 2, active: true },
    { day_of_week: 5, bento_type: "chinese", quantity: 1, active: false }
  ].each do |attributes|
    test_user.subscriptions.find_or_create_by!(day_of_week: attributes[:day_of_week]) do |subscription|
      subscription.assign_attributes(attributes)
      subscription.delivery_area = delivery_area
      subscription.delivery_address = "渋谷区神南1-2-3 ○○ビル 5F"
    end
  end
end

require "rails_helper"

RSpec.describe User do
  describe "関連" do
    it "注文と定期注文設定を持つ" do
      user = create(:user)
      order = create(:order, user: user)
      subscription = create(:subscription, user: user)

      expect(user.orders).to eq [order]
      expect(user.subscriptions).to eq [subscription]
    end
  end

  # あとでモデルに検証を足しても DB の制約を確かめられるように、検証を通さずに保存する（save!(validate: false)）
  describe "DB の制約" do
    it "同じメールアドレスの利用者は保存できない" do
      create(:user, email: "taro@example.com")
      duplicate = build(:user, email: "taro@example.com")

      expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  describe "必須の項目" do
    it "氏名・メールアドレス・パスワード・電話番号があれば保存できる" do
      user = build(:user, name: "山田 太郎", email: "taro@example.com", password: "taro-password1",
                          phone_number: "09012345678")

      expect(user).to be_valid
    end

    it "氏名が空だと保存できない" do
      user = build(:user, name: "")

      expect(user).not_to be_valid
      expect(user.errors.full_messages).to eq ["氏名を入力してください"]
    end

    it "メールアドレスが空だと保存できない" do
      user = build(:user, email: "")

      expect(user).not_to be_valid
      expect(user.errors.full_messages).to eq ["メールアドレスを入力してください"]
    end

    it "パスワードが空だと保存できない" do
      user = build(:user, password: "")

      expect(user).not_to be_valid
      expect(user.errors.full_messages).to eq ["パスワードを入力してください"]
    end

    it "電話番号が空だと保存できない" do
      user = build(:user, phone_number: "")

      expect(user).not_to be_valid
      expect(user.errors.full_messages).to eq ["電話番号を入力してください"]
    end
  end

  describe "氏名" do
    it "50文字は保存でき、51文字は保存できない" do
      longest = build(:user, name: "あ" * 50)
      too_long = build(:user, name: "あ" * 51)

      expect(longest).to be_valid
      expect(too_long).not_to be_valid
      expect(too_long.errors.full_messages).to eq ["氏名は50文字以内で入力してください"]
    end
  end

  describe "メールアドレス" do
    it "@ のない文字は保存できない" do
      user = build(:user, email: "taro.example.com")

      expect(user).not_to be_valid
      expect(user.errors.full_messages).to eq ["メールアドレスは不正な値です"]
    end

    it "登録済みのメールアドレスは保存できない" do
      create(:user, email: "taro@example.com")
      user = build(:user, email: "taro@example.com")

      expect(user).not_to be_valid
      expect(user.errors.full_messages).to eq ["メールアドレスはすでに登録されています"]
    end

    it "大文字と小文字だけが違うメールアドレスは、登録済みとして保存できない" do
      create(:user, email: "taro@example.com")
      user = build(:user, email: "Taro@Example.com")

      expect(user).not_to be_valid
      expect(user.errors.full_messages).to eq ["メールアドレスはすでに登録されています"]
    end

    it "255文字は保存でき、256文字は保存できない" do
      # 「@example.com」が12文字なので、@ の前を243文字にすると255文字になる
      longest = build(:user, email: "#{"a" * 243}@example.com")
      too_long = build(:user, email: "#{"a" * 244}@example.com")

      expect(longest).to be_valid
      expect(too_long).not_to be_valid
      expect(too_long.errors.full_messages).to eq ["メールアドレスは255文字以内で入力してください"]
    end

    it "前後の空白を取り、小文字にそろえて保存する" do
      user = create(:user, email: " Taro@Example.com ")

      expect(user.email).to eq "taro@example.com"
    end
  end

  describe "パスワード" do
    it "7文字は保存できず、8文字は保存できる" do
      too_short = build(:user, password: "abc1234")
      shortest = build(:user, password: "abcd1234")

      expect(too_short).not_to be_valid
      expect(too_short.errors.full_messages).to eq ["パスワードは8文字以上で入力してください"]
      expect(shortest).to be_valid
    end

    it "半角の英字・数字・記号を混ぜた8文字以上は保存できる" do
      user = build(:user, password: "aQkj-8!~")

      expect(user).to be_valid
    end

    it "半角スペースだけの8文字は保存できない" do
      user = build(:user, password: " " * 8)

      expect(user).not_to be_valid
      expect(user.errors.full_messages).to eq ["パスワードは半角の英数字と記号で入力してください"]
    end

    it "途中に半角スペースがあると保存できない" do
      user = build(:user, password: "taro password")

      expect(user).not_to be_valid
      expect(user.errors.full_messages).to eq ["パスワードは半角の英数字と記号で入力してください"]
    end

    it "全角の文字があると保存できない" do
      user = build(:user, password: "ぱすわーどぱすわーど")

      expect(user).not_to be_valid
      expect(user.errors.full_messages).to eq ["パスワードは半角の英数字と記号で入力してください"]
    end

    it "英字だけ（数字なし）は保存できない" do
      user = build(:user, password: "only-letters")

      expect(user).not_to be_valid
      expect(user.errors.full_messages).to eq ["パスワードは英字と数字を両方含めてください"]
    end

    it "数字だけ（英字なし）は保存できない" do
      user = build(:user, password: "12345678")

      expect(user).not_to be_valid
      expect(user.errors.full_messages).to eq ["パスワードは英字と数字を両方含めてください"]
    end

    it "英字と数字だけ（記号なし）は保存できる" do
      user = build(:user, password: "aQkjBkjpXKn8")

      expect(user).to be_valid
    end

    it "72文字は保存でき、73文字は保存できない" do
      longest = build(:user, password: "1#{"a" * 71}")
      too_long = build(:user, password: "1#{"a" * 72}")

      expect(longest).to be_valid
      expect(too_long).not_to be_valid
      expect(too_long.errors.full_messages).to eq ["パスワードは72文字以内で入力してください"]
    end

    it "入力した文字のままでは保存せず、ハッシュ化した値を保存する" do
      user = create(:user, password: "taro-password1")

      expect(user.password_digest).not_to include "taro-password1"
      expect(user.authenticate("taro-password1")).to eq user
    end
  end

  describe "電話番号" do
    it "半角の数字10桁（固定電話）と11桁（携帯電話）は保存できる" do
      expect(build(:user, phone_number: "0312345678")).to be_valid
      expect(build(:user, phone_number: "09012345678")).to be_valid
    end

    it "9桁は保存できない" do
      user = build(:user, phone_number: "031234567")

      expect(user).not_to be_valid
      expect(user.errors.full_messages).to eq ["電話番号は10桁か11桁の半角数字で入力してください。半角のハイフンは、あってもなくても入力できます"]
    end

    it "12桁は保存できない" do
      user = build(:user, phone_number: "090123456789")

      expect(user).not_to be_valid
      expect(user.errors.full_messages).to eq ["電話番号は10桁か11桁の半角数字で入力してください。半角のハイフンは、あってもなくても入力できます"]
    end

    it "半角のハイフン入り（携帯電話の11桁・固定電話の10桁）は、ハイフンを取り除いて保存する" do
      mobile = create(:user, phone_number: "090-1234-5678")
      landline = create(:user, phone_number: "03-1234-5678")

      expect(mobile.phone_number).to eq "09012345678"
      expect(landline.phone_number).to eq "0312345678"
    end

    it "半角のハイフンを取り除いたあとが9桁だと保存できない" do
      user = build(:user, phone_number: "03-1234-567")

      expect(user).not_to be_valid
      expect(user.errors.full_messages).to eq ["電話番号は10桁か11桁の半角数字で入力してください。半角のハイフンは、あってもなくても入力できます"]
    end

    it "半角のハイフンを取り除いたあとが12桁だと保存できない" do
      user = build(:user, phone_number: "090-1234-56789")

      expect(user).not_to be_valid
      expect(user.errors.full_messages).to eq ["電話番号は10桁か11桁の半角数字で入力してください。半角のハイフンは、あってもなくても入力できます"]
    end

    it "半角のハイフンだけだと、空として扱い保存できない" do
      user = build(:user, phone_number: "-")

      expect(user).not_to be_valid
      expect(user.errors.full_messages).to eq ["電話番号を入力してください"]
    end

    it "全角のハイフン入りは保存できない" do
      user = build(:user, phone_number: "090－1234－5678")

      expect(user).not_to be_valid
      expect(user.errors.full_messages).to eq ["電話番号は10桁か11桁の半角数字で入力してください。半角のハイフンは、あってもなくても入力できます"]
    end

    it "全角の数字は保存できない" do
      user = build(:user, phone_number: "０９０１２３４５６７８")

      expect(user).not_to be_valid
      expect(user.errors.full_messages).to eq ["電話番号は10桁か11桁の半角数字で入力してください。半角のハイフンは、あってもなくても入力できます"]
    end

    it "数字でない文字が混ざると保存できない" do
      user = build(:user, phone_number: "0901234567a")

      expect(user).not_to be_valid
      expect(user.errors.full_messages).to eq ["電話番号は10桁か11桁の半角数字で入力してください。半角のハイフンは、あってもなくても入力できます"]
    end

    it "数字のあとに改行が続く値は保存できない" do
      user = build(:user, phone_number: "09012345678\n0")

      expect(user).not_to be_valid
    end

    it "前後の半角の空白を取り除いて保存する" do
      user = create(:user, phone_number: " 09012345678 ")

      expect(user.phone_number).to eq "09012345678"
    end
  end

  describe "ある提供日の注文の個数の合計（ordered_quantity_on）" do
    it "注文済 2個・受取済 1個を足して 3個。キャンセル済み・別の提供日・ほかの利用者の注文は数えない" do
      user = create(:user)
      japanese_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3),
                                          bento: create(:bento, bento_type: "japanese"))
      western_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3), bento: create(:bento, bento_type: "western"))
      next_day_menu = create(:daily_menu, served_on: Date.new(2026, 12, 4))
      create(:order, user: user, daily_menu: japanese_menu, quantity: 2, status: "ordered")
      # 別の弁当の献立でも、同じ提供日なら数える
      create(:order, user: user, daily_menu: western_menu, quantity: 1, status: "received")
      create(:order, user: user, daily_menu: japanese_menu, quantity: 3, status: "canceled")
      create(:order, user: user, daily_menu: next_day_menu, quantity: 3)
      create(:order, user: create(:user), daily_menu: japanese_menu, quantity: 3)

      expect(user.ordered_quantity_on(Date.new(2026, 12, 3))).to eq 3
    end

    it "定期注文由来の注文（2個）も数える" do
      user = create(:user)
      daily_menu = create(:daily_menu, served_on: Date.new(2026, 12, 3))
      create(:order, user: user, daily_menu: daily_menu, quantity: 2, subscription: create(:subscription, user: user))

      expect(user.ordered_quantity_on(Date.new(2026, 12, 3))).to eq 2
    end

    it "その提供日に注文が無ければ 0" do
      expect(create(:user).ordered_quantity_on(Date.new(2026, 12, 3))).to eq 0
    end
  end

  describe ".authenticate_by" do
    it "メールアドレスの大文字と小文字が違っても、その利用者を返す" do
      user = create(:user, email: "taro@example.com", password: "user-password1")

      expect(described_class.authenticate_by(email: "Taro@Example.com", password: "user-password1")).to eq user
    end
  end

  describe "請求金額（billed_amount）" do
    it "提供日がその月の注文のうち、キャンセル済みを除いた合計金額を足す" do
      user = create(:user)
      { Date.new(2026, 12, 1) => ["ordered", 1296], Date.new(2026, 12, 31) => ["received", 648],
        Date.new(2026, 12, 15) => ["canceled", 1296], Date.new(2026, 11, 30) => ["ordered", 648],
        Date.new(2027, 1, 1) => ["ordered", 648] }.each do |served_on, (status, total_price)|
        create(:order, user: user, status: status, total_price: total_price,
                       daily_menu: create(:daily_menu, served_on: served_on))
      end

      expect(user.billed_amount(Date.new(2026, 12, 1))).to eq 1944
    end

    it "締切を過ぎた注文済の注文（受け取っていない）は入り、あとから管理者がキャンセル済にすると入らなくなる" do
      user = create(:user)
      order = create(:order, user: user, status: "ordered", total_price: 648,
                             daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 7)))

      travel_to Time.zone.local(2026, 12, 7, 10, 0, 1) do
        expect(user.billed_amount(Date.new(2026, 12, 7))).to eq 648
        order.update!(status: "canceled")
        expect(user.billed_amount(Date.new(2026, 12, 7))).to eq 0
      end
    end

    it "ほかの利用者の注文は入らない" do
      user = create(:user)
      create(:order, user: create(:user, email: "hanako@example.com"), total_price: 648,
                     daily_menu: create(:daily_menu, served_on: Date.new(2026, 12, 7)))

      expect(user.billed_amount(Date.new(2026, 12, 7))).to eq 0
    end
  end
end

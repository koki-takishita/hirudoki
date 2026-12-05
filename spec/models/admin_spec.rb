require "rails_helper"

RSpec.describe Admin do
  describe "必須の項目" do
    it "氏名・メールアドレス・パスワードがあれば保存できる" do
      admin = build(:admin, name: "管理者", email: "admin@example.com", password: "admin-password")

      expect(admin).to be_valid
    end

    it "氏名が空だと保存できない" do
      admin = build(:admin, name: "")

      expect(admin).not_to be_valid
      expect(admin.errors.full_messages).to eq ["氏名を入力してください"]
    end

    it "メールアドレスが空だと保存できない" do
      admin = build(:admin, email: "")

      expect(admin).not_to be_valid
      expect(admin.errors.full_messages).to eq ["メールアドレスを入力してください"]
    end

    it "パスワードが空だと保存できない" do
      admin = build(:admin, password: "")

      expect(admin).not_to be_valid
      expect(admin.errors.full_messages).to eq ["パスワードを入力してください"]
    end
  end

  describe "メールアドレス" do
    it "@ のない文字は保存できない" do
      admin = build(:admin, email: "admin.example.com")

      expect(admin).not_to be_valid
      expect(admin.errors.full_messages).to eq ["メールアドレスは不正な値です"]
    end

    it "登録済みのメールアドレスは保存できない" do
      create(:admin, email: "admin@example.com")
      admin = build(:admin, email: "admin@example.com")

      expect(admin).not_to be_valid
      expect(admin.errors.full_messages).to eq ["メールアドレスはすでに存在します"]
    end

    it "大文字と小文字だけが違うメールアドレスは、登録済みとして保存できない" do
      create(:admin, email: "admin@example.com")
      admin = build(:admin, email: "Admin@Example.com")

      expect(admin).not_to be_valid
      expect(admin.errors.full_messages).to eq ["メールアドレスはすでに存在します"]
    end

    it "前後の空白を取り、小文字にそろえて保存する" do
      admin = create(:admin, email: " Admin@Example.com ")

      expect(admin.email).to eq "admin@example.com"
    end
  end

  describe "パスワード" do
    it "7文字は保存できず、8文字は保存できる" do
      too_short = build(:admin, password: "a" * 7)
      shortest = build(:admin, password: "a" * 8)

      expect(too_short).not_to be_valid
      expect(too_short.errors.full_messages).to eq ["パスワードは8文字以上で入力してください"]
      expect(shortest).to be_valid
    end

    it "半角スペースだけの7文字も、8文字に足りないので保存できない" do
      admin = build(:admin, password: " " * 7)

      expect(admin).not_to be_valid
      expect(admin.errors.full_messages).to eq ["パスワードは8文字以上で入力してください"]
    end

    it "入力した文字のままでは保存せず、ハッシュ化した値を保存する" do
      admin = create(:admin, password: "admin-password")

      expect(admin.password_digest).not_to include "admin-password"
      expect(admin.authenticate("admin-password")).to eq admin
    end
  end

  describe ".authenticate_by" do
    it "メールアドレスとパスワードが合っていれば、その管理者を返す" do
      admin = create(:admin, email: "admin@example.com", password: "admin-password")

      expect(described_class.authenticate_by(email: "admin@example.com", password: "admin-password")).to eq admin
    end

    it "メールアドレスの大文字と小文字が違っても、その管理者を返す" do
      admin = create(:admin, email: "admin@example.com", password: "admin-password")

      expect(described_class.authenticate_by(email: "Admin@Example.com", password: "admin-password")).to eq admin
    end

    it "パスワードが違えば nil を返す" do
      create(:admin, email: "admin@example.com", password: "admin-password")

      expect(described_class.authenticate_by(email: "admin@example.com", password: "wrong-password")).to be_nil
    end
  end
end

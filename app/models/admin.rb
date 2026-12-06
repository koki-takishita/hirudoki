class Admin < ApplicationRecord
  has_secure_password

  # 大文字と小文字だけが違うメールアドレスを、同じものとして扱う（一意の判定と、ログインのときの検索）
  normalizes :email, with: ->(email) { email.strip.downcase }

  validates :name, presence: true
  validates :email, presence: true, uniqueness: true
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true
  # allow_blank にすると、空白だけのパスワードが長さの検証を通ってしまう
  validates :password, length: { minimum: 8 }, allow_nil: true
end

class Admin < ApplicationRecord
  has_secure_password

  # 大文字と小文字だけが違うメールアドレスを、同じものとして扱う（一意の判定と、ログインのときの検索）
  normalizes :email, with: ->(email) { email.strip.downcase }

  validates :name, presence: true
  validates :email, presence: true, uniqueness: true
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true
  validates :password, length: { minimum: 8 }, allow_blank: true
end

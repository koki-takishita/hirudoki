class User < ApplicationRecord
  has_secure_password

  has_many :orders, dependent: :restrict_with_error
  has_many :subscriptions, dependent: :restrict_with_error

  # 大文字と小文字だけが違うメールアドレスを、同じものとして扱う（一意の判定と、ログインのときの検索）
  normalizes :email, with: ->(email) { email.strip.downcase }
end

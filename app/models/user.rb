class User < ApplicationRecord
  has_secure_password

  has_many :orders, dependent: :restrict_with_error
  has_many :subscriptions, dependent: :restrict_with_error

  # 大文字と小文字だけが違うメールアドレスを、同じものとして扱う（一意の判定と、ログインのときの検索）
  normalizes :email, with: ->(email) { email.strip.downcase }
  # 「090-1234-5678」のような書き方でも登録できるように、半角のハイフンを取り除き、数字だけで保存する
  # 全角の数字・全角のハイフン・途中の空白は直さず、検証で入力エラーにする
  normalizes :phone_number, with: ->(phone_number) { phone_number.strip.delete("-") }

  validates :name, presence: true, length: { maximum: 50 }
  validates :email, presence: true, uniqueness: true, length: { maximum: 255 }
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true
  # allow_blank にすると、空白だけのパスワードが長さの検証を通ってしまう
  validates :password, length: { minimum: 8 }, allow_nil: true
  # 使えるのは、半角の英数字と記号（! から ~ まで）。空白と全角の文字は使えない
  validates :password, format: { with: /\A[!-~]+\z/ }, allow_nil: true
  validate :password_must_include_letter_and_digit
  validates :phone_number, presence: true
  # 10桁は固定電話、11桁は携帯電話
  validates :phone_number, format: { with: /\A\d{10,11}\z/ }, allow_blank: true

  # キャンセル済みを除く。手動注文も、定期注文由来の注文も数える（課題の 3-5）
  def ordered_quantity_on(served_on)
    orders.not_canceled.joins(:daily_menu).where(daily_menus: { served_on: served_on }).sum(:quantity)
  end

  # ある月の請求金額（課題の 3-6）。注文時に控えた合計金額を足し、今の税率では計算し直さない
  def billed_amount(date)
    orders.not_canceled.served_in_month(date).sum(:total_price)
  end

  private

  # 英字と数字を、どちらも1文字以上含める（記号は任意）。推測されやすい「英字だけ」「数字だけ」を止める
  # 使えない文字が入っているときは、そちらのエラーだけを出す
  def password_must_include_letter_and_digit
    return if password.nil? || errors.added?(:password, :invalid, value: password)
    return if password.match?(/[A-Za-z]/) && password.match?(/\d/)

    errors.add(:password, :letter_and_digit_required)
  end
end

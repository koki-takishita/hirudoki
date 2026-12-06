class Bento < ApplicationRecord
  IMAGE_CONTENT_TYPES = %w[image/jpeg image/png image/webp].freeze
  IMAGE_MAX_BYTES = 15.megabytes

  # validate: true が無いと、4つ以外の値を代入した時点で例外（ArgumentError）になり、入力エラーとして返せない
  enum :bento_type, { japanese: "japanese", western: "western", chinese: "chinese", healthy: "healthy" }, validate: true

  # thumb は、管理画面の一覧（40×40）と編集（96×72）に出す縮小した画像。画素の細かい画面でもぼやけないように、2倍の大きさで作る
  # large は、利用者の画面の献立一覧と献立の詳細に出す画像。スマホの幅（390px）いっぱいに出すので、2倍の大きさで作る
  has_one_attached :image do |attachable|
    attachable.variant :thumb, resize_to_fill: [192, 144]
    attachable.variant :large, resize_to_fill: [800, 600]
  end

  # 日別献立から参照されている弁当は削除できない（課題の 3-7）
  has_many :daily_menus, dependent: :restrict_with_error
  # 評価は、その日の献立ではなく弁当ごとに集める（全提供日の注文に付いた評価）
  has_many :orders, through: :daily_menus
  has_many :reviews, through: :orders

  validates :name, presence: true, length: { maximum: 50 }
  validates :description, length: { maximum: 500 }
  validates :price, presence: true
  # 価格と表示順は integer のカラムなので、上限が無いと、約21億を超える数字を保存するときに例外になる
  validates :price, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: 99_999 },
                    allow_blank: true
  validates :position, presence: true
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: 9_999 },
                       allow_blank: true
  validates :for_sale, inclusion: { in: [true, false] }
  validate :image_must_be_acceptable
  validate :bento_type_must_stay_unique_in_daily_menus, if: :bento_type_changed?

  # 画面に出す平均（小数第1位まで）。評価が1件も無いときは nil
  # 星の数も、この丸めた数から決める（丸める前の平均から決めると、同じ「4.5」で星の数が変わる）
  def average_rating
    reviews.average(:rating)&.round(1)
  end

  def price_with_tax
    price + ConsumptionTax.amount_for(price)
  end

  private

  # 同じ提供日に、同じ弁当タイプの献立は1件まで（課題の 2-3）。弁当タイプを変えると、日別献立の検証を通らずに重なりができる
  # DB のこの弁当は、まだ変える前のタイプなので、新しいタイプで探しても自分の献立は当たらない
  def bento_type_must_stay_unique_in_daily_menus
    served_dates = daily_menus.select(:served_on)
    same_type_menus = DailyMenu.joins(:bento).where(served_on: served_dates, bentos: { bento_type: bento_type })
    errors.add(:bento_type, :taken_in_daily_menus) if same_type_menus.exists?
  end

  # content_type は、Active Storage が中身の先頭を見て決めた値（名前を .jpg にした PDF は PDF と判定される）
  # 先頭を見ても種類が分からないファイル（テキストなど）は、名前と送られてきた種類で決まるので、.jpg なら通る
  def image_must_be_acceptable
    return unless image.attached?

    errors.add(:image, :content_type) unless IMAGE_CONTENT_TYPES.include?(image.content_type)
    errors.add(:image, :too_large) if image.byte_size > IMAGE_MAX_BYTES
  end
end

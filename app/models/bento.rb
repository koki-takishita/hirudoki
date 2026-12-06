class Bento < ApplicationRecord
  # validate: true が無いと、4つ以外の値を代入した時点で例外（ArgumentError）になり、入力エラーとして返せない
  enum :bento_type, { japanese: "japanese", western: "western", chinese: "chinese", healthy: "healthy" }, validate: true

  validates :name, presence: true, length: { maximum: 50 }
  validates :description, length: { maximum: 500 }
  # 価格と表示順は integer のカラムなので、上限が無いと、約21億を超える数字を保存するときに例外になる
  validates :price, presence: true
  validates :price, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: 99_999 },
                    allow_blank: true
  validates :position, presence: true
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: 9_999 },
                       allow_blank: true
  validates :for_sale, inclusion: { in: [true, false] }
end

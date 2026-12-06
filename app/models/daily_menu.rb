class DailyMenu < ApplicationRecord
  belongs_to :bento
  has_many :orders, dependent: :restrict_with_error

  validates :served_on, presence: true
  validates :capacity, presence: true
  # 提供数上限は integer のカラムなので、上限が無いと、約21億を超える数字を保存するときに例外になる
  validates :capacity, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: 9_999 },
                       allow_blank: true
  validate :bento_type_must_be_unique_on_served_on

  private

  # 同じ提供日に、同じ弁当タイプの献立は1件まで（課題の 2-3）
  # 弁当タイプは弁当のテーブルが持つので、DB の一意制約では表せない
  def bento_type_must_be_unique_on_served_on
    return if bento.nil? || served_on.nil?

    same_type_menus = DailyMenu.joins(:bento).where(served_on: served_on, bentos: { bento_type: bento.bento_type })
    errors.add(:bento, :bento_type_taken) if same_type_menus.where.not(id: id).exists?
  end
end

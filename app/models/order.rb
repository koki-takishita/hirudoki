class Order < ApplicationRecord
  belongs_to :user
  belongs_to :daily_menu
  belongs_to :delivery_area
  # 値があれば定期注文由来、nil なら手動注文
  belongs_to :subscription, optional: true
  has_one :review, dependent: :restrict_with_error

  # validate: true が無いと、3つ以外の値を代入した時点で例外（ArgumentError）になり、入力エラーとして返せない
  enum :status, { ordered: "ordered", received: "received", canceled: "canceled" }, validate: true

  def subtotal_for(quantity)
    # 割引単価が単価より大きくても、マイナスの金額にしない（課題の 3-4）
    [unit_price - unit_discount, 0].max * quantity
  end

  def total_for(quantity)
    subtotal = subtotal_for(quantity)
    subtotal + ConsumptionTax.amount_for(subtotal)
  end

  # 今の税率で計算し直すと、税率が変わったあとに、小計 ＋ 消費税が保存済みの合計金額と合わなくなる
  def included_tax
    total_price - subtotal_for(quantity)
  end
end

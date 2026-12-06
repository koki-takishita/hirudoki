class Order < ApplicationRecord
  belongs_to :user
  belongs_to :daily_menu
  belongs_to :delivery_area
  # 値があれば定期注文由来、nil なら手動注文
  belongs_to :subscription, optional: true
  has_one :review, dependent: :restrict_with_error

  # validate: true が無いと、3つ以外の値を代入した時点で例外（ArgumentError）になり、入力エラーとして返せない
  enum :status, { ordered: "ordered", received: "received", canceled: "canceled" }, validate: true

  # 請求は、注文した日ではなく、提供日がその月の注文が対象（課題の 3-6）。date は、その月の中の日付
  scope :served_in_month, ->(date) { joins(:daily_menu).where(daily_menus: { served_on: date.all_month }) }

  scope :served_on, ->(date) { joins(:daily_menu).where(daily_menus: { served_on: date }) }
  # 同じ配達エリアの注文、同じ配達先の注文が続けて並ぶようにする。最後の id は、同じ配達先の中の並びを毎回同じにするため
  scope :in_delivery_order, lambda {
    joins(:delivery_area).order("delivery_areas.postal_code", :delivery_address, :id)
  }

  def subtotal_for(quantity)
    # 割引単価が単価より大きくても、マイナスの金額にしない（課題の 3-4）
    [unit_price - unit_discount, 0].max * quantity
  end

  # 今の税率で計算し直すと、税率が変わったあとに、小計 ＋ 消費税が保存済みの合計金額と合わなくなる
  def included_tax
    total_price - subtotal_for(quantity)
  end

  # キャンセル済みの注文は請求しない（課題の 3-6）。合計金額は書き換えず、請求の表に出す額だけを 0 にする
  def billed_amount
    canceled? ? 0 : total_price
  end
end

class Order < ApplicationRecord
  belongs_to :user
  belongs_to :daily_menu
  belongs_to :delivery_area
  # 値があれば定期注文由来、nil なら手動注文
  belongs_to :subscription, optional: true
  has_one :review, dependent: :restrict_with_error

  # validate: true が無いと、3つ以外の値を代入した時点で例外（ArgumentError）になり、入力エラーとして返せない
  enum :status, { ordered: "ordered", received: "received", canceled: "canceled" }, validate: true

  # 1回の注文で選べる個数（課題の 3-5）
  QUANTITIES = (1..3)

  # 前後の空白を取り除く。strip は全角の空白を取り除かないので、[[:space:]] で探す。住所の途中の空白は変えない
  normalizes :delivery_address, with: lambda { |delivery_address|
    delivery_address.gsub(/\A[[:space:]]+|[[:space:]]+\z/, "")
  }

  validates :quantity, numericality: { only_integer: true, in: QUANTITIES, message: :inclusion }
  validates :delivery_address, presence: true, length: { maximum: 255 }

  # 入力を渡さないとき（入力の画面を初めて開いたとき）は、1個を選んだ状態にする
  def self.build_manual(user:, daily_menu:, attributes: { quantity: QUANTITIES.first })
    new(attributes) do |order|
      order.user = user
      order.daily_menu = daily_menu
      order.unit_price = daily_menu.bento.price
      # 割引は定期注文由来の注文だけ（課題の 3-4）
      order.unit_discount = 0
    end
  end

  def use_latest_delivery
    latest_order = user.orders.order(created_at: :desc, id: :desc).first
    # 直近の注文の配達エリアが無効なら、配達先住所も入れない（先方に確認した）。それより前の注文は見ない
    return if latest_order.nil? || !latest_order.delivery_area.active?

    self.delivery_area = latest_order.delivery_area
    self.delivery_address = latest_order.delivery_address
  end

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

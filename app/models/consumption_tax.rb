# 消費税の税率は、ここだけに書く（税率が変わったら、この数字を変える）
class ConsumptionTax
  RATE_PERCENT = 8

  # 整数どうしの割り算なので、1円未満は切り捨てられる
  # 小数（0.08）を掛ける形にしないのは、税率と金額によって、小数の誤差で1円ずれることがあるため
  def self.amount_for(subtotal)
    subtotal * RATE_PERCENT / 100
  end
end

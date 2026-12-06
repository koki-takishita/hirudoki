# 届け方の内容（何個を、どこへ届けるか）。注文と定期注文設定に共通の項目の決まり
# 定期注文の生成で、設定の個数と配達先住所がそのまま注文に写される。設定で通った値は注文でも通らなければならないので、
# 同じ決まりを1か所に書く。配達エリアが有効かどうかは、確かめる場面がモデルごとに違うので、ここには書かない
module DeliveryDetails
  extend ActiveSupport::Concern

  # 選べる個数（課題の 3-5、4章）
  QUANTITIES = (1..3)

  included do
    # 前後の空白を取り除く。strip は全角の空白を取り除かないので、[[:space:]] で探す。住所の途中の空白は変えない
    normalizes :delivery_address, with: lambda { |delivery_address|
      delivery_address.gsub(/\A[[:space:]]+|[[:space:]]+\z/, "")
    }

    validates :quantity, numericality: { only_integer: true, in: QUANTITIES, message: :inclusion }
    validates :delivery_address, presence: true, length: { maximum: 255 }
  end
end

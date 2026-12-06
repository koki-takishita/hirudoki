class MypagesController < ApplicationController
  # スマホの画面で、カードを何度も送らずに次のページへ進める件数
  ORDERS_PER_PAGE = 10

  def show
    @pagy, @orders = pagy(:offset, current_user.orders.in_history_order.preload(daily_menu: :bento),
                          limit: ORDERS_PER_PAGE)
  end
end

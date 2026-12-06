class MypagesController < ApplicationController
  # 注文履歴はスマホで見るカードで、1件が高い。管理画面の表と同じ20件だと画面が長くなるので、10件にする
  ORDERS_PER_PAGE = 10

  def show
    @pagy, @orders = pagy(:offset, current_user.orders.in_history_order.preload(daily_menu: :bento),
                          limit: ORDERS_PER_PAGE)
  end
end

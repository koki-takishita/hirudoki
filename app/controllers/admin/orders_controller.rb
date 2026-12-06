class Admin
  class OrdersController < Admin::ApplicationController
    def index
      # 提供日が無い・読めない値が送られたら、エラーにせず、絞り込まずに全部を出す
      @served_on = date_from_param(params[:served_on])
      orders = Order.in_history_order.preload(:user, daily_menu: :bento)
      orders = orders.served_on(@served_on) if @served_on
      @pagy, @orders = pagy(:offset, orders)
    end

    def show
      @order = Order.find(params.expect(:id))
    end
  end
end

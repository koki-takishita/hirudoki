class Admin
  class ProductionDeliveryListsController < Admin::ApplicationController
    def show
      # 日付が無い・読めない値が送られたら、エラーにせず今日にする
      @date = date_from_param(params[:date]) || Date.current
      # 製造の表は、ページに関係なく、その日の献立をすべて出す。弁当の表示順で並べるので、弁当を JOIN して読み込む
      @daily_menus = DailyMenu.where(served_on: @date).eager_load(:bento).preload(:not_canceled_orders)
                              .merge(Bento.order(:position)).order(:id)
      @pagy, @orders = pagy(:offset, Order.not_canceled.served_on(@date).in_delivery_order
                                          .preload(:user, :delivery_area, daily_menu: :bento))
    end
  end
end

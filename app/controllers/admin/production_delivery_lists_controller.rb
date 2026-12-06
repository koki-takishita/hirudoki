class Admin
  class ProductionDeliveryListsController < Admin::ApplicationController
    def show
      @date = date_from_param(params[:date]) || Date.current
      @daily_menus = DailyMenu.where(served_on: @date).eager_load(:bento).preload(:not_canceled_orders)
                              .merge(Bento.order(:position)).order(:id)
      @pagy, @orders = pagy(:offset, Order.not_canceled.served_on(@date).in_delivery_order
                                          .preload(:user, :delivery_area, daily_menu: :bento))
    end
  end
end

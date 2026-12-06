class Admin
  class ProductionDeliveryListsController < Admin::ApplicationController
    def show
      @date = selected_date
      # 製造の表は、ページに関係なく、その日の献立をすべて出す。弁当の表示順で並べるので、弁当を JOIN して読み込む
      @daily_menus = DailyMenu.where(served_on: @date).eager_load(:bento).preload(:not_canceled_orders)
                              .merge(Bento.order(:position)).order(:id)
      @pagy, @orders = pagy(:offset, Order.not_canceled.served_on(@date).in_delivery_order
                                          .preload(:user, :delivery_area, daily_menu: :bento))
    end

    private

    # 日付は「2026-12-03」の形で受け取る。ほかの値・存在しない日付（2026-02-30）が送られたら、エラーにせず今日にする
    def selected_date
      match = params[:date].to_s.match(/\A(\d{4})-(\d{2})-(\d{2})\z/)
      return Date.current if match.nil?

      year, month, day = match.captures.map(&:to_i)
      Date.valid_date?(year, month, day) ? Date.new(year, month, day) : Date.current
    end
  end
end

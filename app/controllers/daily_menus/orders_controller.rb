module DailyMenus
  class OrdersController < ApplicationController
    def new
      # 開けるかどうかは、献立の詳細と同じにする（非販売・締切後・範囲外は 404。売り切れは開ける）
      @daily_menu = DailyMenu.listed(Time.current).find(params.expect(:daily_menu_id))
      # listed の献立は、どれも注文を受け付ける提供日
      @orderable = true
      @order = Order.build_manual(user: current_user, daily_menu: @daily_menu)
      @order.use_latest_delivery
      @latest_delivery_used = @order.delivery_area.present?
    end

    def create
      now = Time.current
      # 注文の入力を開いたまま締切を過ぎた人には、404 ではなく、入力を残して理由を出す
      # そのため、締切後・範囲外の献立もここでは見つけ、place が断る。非販売は、ここでも 404
      @daily_menu = DailyMenu.for_sale.find(params.expect(:daily_menu_id))
      @order = Order.build_manual(user: current_user, daily_menu: @daily_menu, attributes: order_params)

      if @order.place(at: now)
        redirect_to order_path(@order), notice: t("daily_menus.orders.create.success")
      else
        @orderable = @daily_menu.orderable?(now)
        render :new, status: :unprocessable_content
      end
    end

    private

    def order_params
      params.expect(order: %i[quantity delivery_area_id delivery_address])
    end
  end
end

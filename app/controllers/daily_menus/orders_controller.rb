module DailyMenus
  class OrdersController < ApplicationController
    before_action :set_daily_menu

    def new
      @order = Order.build_manual(user: current_user, daily_menu: @daily_menu)
      @order.use_latest_delivery
      @latest_delivery_used = @order.delivery_area.present?
    end

    def create
      @order = Order.build_manual(user: current_user, daily_menu: @daily_menu, attributes: order_params)

      if @order.place(at: Time.current)
        redirect_to order_path(@order), notice: t("daily_menus.orders.create.success")
      else
        render :new, status: :unprocessable_content
      end
    end

    private

    # 非販売の弁当の献立は、URL で直接開いても 404 にする
    # 締切後・15日先より先・売り切れの献立は、画面を出して、保存のときに理由を出して断る
    # （画面を開いたまま締切を過ぎた人にも、同じ場所で理由を出せる）
    def set_daily_menu
      @daily_menu = DailyMenu.for_sale.find(params.expect(:daily_menu_id))
    end

    def order_params
      params.expect(order: %i[quantity delivery_area_id delivery_address])
    end
  end
end

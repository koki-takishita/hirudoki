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

    # 変えられるのはステータスだけ
    def update
      @order = Order.find(params.expect(:id))

      if @order.change_status(order_params[:status])
        redirect_to admin_order_path(@order), notice: t("admin.orders.update.success")
      else
        # 入力はセレクト1つで、選び直すことが無いので、画面を出し直さず、詳細へ移して理由を出す
        redirect_to admin_order_path(@order), alert: @order.errors.full_messages.join("。")
      end
    end

    private

    def order_params
      params.expect(order: [:status])
    end
  end
end

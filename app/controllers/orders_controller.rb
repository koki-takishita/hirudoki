class OrdersController < ApplicationController
  def show
    @order = current_user.orders.find(params.expect(:id))
    @changeable = @order.changeable_by_user?(Time.current)
  end

  def edit
    now = Time.current
    @order = current_user.orders.find(params.expect(:id))
    return if @order.changeable_by_user?(now)

    # 締切後・受取済・キャンセル済の注文も、注文詳細は見られるので、404 にせず、注文詳細で理由を出す
    @order.add_unchangeable_error(now)
    redirect_to order_path(@order), alert: @order.errors.full_messages.to_sentence
  end

  # 変えられるのは個数だけ（キャンセルは Orders::CancellationsController）
  def update
    @order = current_user.orders.find(params.expect(:id))

    if @order.change_quantity(order_params[:quantity], at: Time.current)
      redirect_to order_path(@order), notice: t("orders.update.success")
    else
      render :edit, status: :unprocessable_content
    end
  end

  private

  def order_params
    params.expect(order: [:quantity])
  end
end

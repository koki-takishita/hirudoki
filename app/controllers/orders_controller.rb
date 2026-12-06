class OrdersController < ApplicationController
  def show
    @order = current_user.orders.find(params.expect(:id))
    @changeable = @order.changeable_by_user?(Time.current)
  end

  def edit
    @order = current_user.orders.find(params.expect(:id))
    redirect_as_unchangeable unless @order.changeable_by_user?(Time.current)
  end

  def update
    now = Time.current
    @order = current_user.orders.find(params.expect(:id))

    if @order.change_quantity(order_params[:quantity], at: now)
      redirect_to order_path(@order), notice: t("orders.update.success")
    elsif @order.changeable_by_user?(now)
      render :edit, status: :unprocessable_content
    else
      redirect_as_unchangeable
    end
  end

  private

  def order_params
    params.expect(order: [:quantity])
  end

  # 締切後・受取済・キャンセル済の注文も、注文詳細は見られるので、404 にせず、注文詳細へ移す
  def redirect_as_unchangeable
    redirect_to order_path(@order), alert: t("orders.unchangeable")
  end
end

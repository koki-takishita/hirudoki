class OrdersController < ApplicationController
  def show
    @order = current_user.orders.find(params.expect(:id))
    @changeable = @order.changeable_by_user?(Time.current)
  end

  def edit
    @order = current_user.orders.find(params.expect(:id))
    redirect_as_unchangeable unless @order.changeable_by_user?(Time.current)
  end

  # 変えられるのは個数だけ（キャンセルは Orders::CancellationsController）
  def update
    # 保存と、断ったあとの画面の出し分けを、同じ時刻で判定する
    now = Time.current
    @order = current_user.orders.find(params.expect(:id))

    if @order.change_quantity(order_params[:quantity], at: now)
      redirect_to order_path(@order), notice: t("orders.update.success")
    elsif @order.changeable_by_user?(now)
      # 個数の条件（残数・同じ提供日の合計3個まで）で断られた。選び直せるので、理由を付けて出し直す
      render :edit, status: :unprocessable_content
    else
      # 画面を開いたあとに、締切を過ぎたか、注文済でなくなった。選び直しても変えられないので、edit を開いたときと同じにする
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

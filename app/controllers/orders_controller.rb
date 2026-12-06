class OrdersController < ApplicationController
  def show
    @order = current_user.orders.find(params.expect(:id))
  end
end

module Orders
  class CancellationsController < ApplicationController
    def create
      order = current_user.orders.find(params.expect(:order_id))

      if order.cancel(at: Time.current)
        redirect_to order_path(order), notice: t("orders.cancellations.create.success")
      else
        redirect_to order_path(order), alert: order.errors.full_messages.to_sentence
      end
    end
  end
end

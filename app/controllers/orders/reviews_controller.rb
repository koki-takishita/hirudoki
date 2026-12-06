module Orders
  class ReviewsController < ApplicationController
    def new
      @order = current_user.orders.find(params.expect(:order_id))
      return redirect_as_unreviewable unless @order.reviewable?

      @review = Review.new(order: @order)
    end

    def create
      @order = current_user.orders.find(params.expect(:order_id))
      @review = Review.new(review_params.merge(order: @order))

      if @review.save_with_order_lock
        redirect_to order_path(@order), notice: t("orders.reviews.create.success")
      elsif @order.reviewable?
        # 入力（評価が未選択・コメントが長い）で断られた。入れ直せるので、理由を付けて出し直す
        render :new, status: :unprocessable_content
      else
        # 画面を開いたあとに、評価済みになったか、受取済でなくなった。入れ直しても投稿できないので、new を開いたときと同じにする
        redirect_as_unreviewable
      end
    end

    private

    def review_params
      params.expect(review: %i[rating comment])
    end

    # 受取済でない注文・評価済みの注文も、注文詳細は見られるので、404 にせず、注文詳細へ移す
    def redirect_as_unreviewable
      redirect_to order_path(@order), alert: t("orders.unreviewable")
    end
  end
end

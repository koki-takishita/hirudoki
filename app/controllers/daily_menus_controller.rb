class DailyMenusController < ApplicationController
  allow_unauthenticated_access only: %i[index show]

  # スマホで画面が長くなりすぎないように、マイページの注文履歴と同じ件数にする
  REVIEWS_PER_PAGE = 10

  def index
    now = Time.current
    @served_dates = DailyMenu.orderable_dates(now)
    @served_on = selected_served_on
    @bento_type = selected_bento_type
    @daily_menus = DailyMenu.listed(now).where(served_on: @served_on)
                            .preload(:not_canceled_orders, bento: { image_attachment: :blob })
                            .merge(Bento.order(:position)).order(:id)
    @daily_menus = @daily_menus.where(bentos: { bento_type: @bento_type }) if @bento_type
  end

  def show
    @daily_menu = DailyMenu.listed(Time.current).find(params.expect(:id))
    @bento = @daily_menu.bento
    @pagy, @reviews = pagy(:offset, @bento.reviews.order(created_at: :desc, id: :desc), limit: REVIEWS_PER_PAGE)
  end

  private

  def selected_served_on
    @served_dates.find { |date| date.iso8601 == params[:served_on] } || @served_dates.first
  end

  def selected_bento_type
    Bento.bento_types.keys.find { |bento_type| bento_type == params[:bento_type] }
  end
end

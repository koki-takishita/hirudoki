class DailyMenusController < ApplicationController
  allow_unauthenticated_access only: %i[index show]

  # 評価の一覧は、弁当の内容と注文のボタンの下に出す。スマホで長くなりすぎないように、マイページの注文履歴と同じ10件にする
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
    # 一覧に出さない献立（非販売・締切後・範囲外）は、URL で直接開いても 404 にする
    @daily_menu = DailyMenu.listed(Time.current).find(params.expect(:id))
    @bento = @daily_menu.bento
    @pagy, @reviews = pagy(:offset, @bento.reviews.order(created_at: :desc, id: :desc), limit: REVIEWS_PER_PAGE)
  end

  private

  # 選択肢に無い提供日（範囲の外・日付として読めない値）が送られたら、先頭の日にする
  def selected_served_on
    @served_dates.find { |date| date.iso8601 == params[:served_on] } || @served_dates.first
  end

  # 4つ以外の弁当タイプが送られたら、絞り込まない（「すべて」）
  def selected_bento_type
    Bento.bento_types.keys.find { |bento_type| bento_type == params[:bento_type] }
  end
end

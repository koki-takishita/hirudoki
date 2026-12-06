class Admin
  class UsersController < Admin::ApplicationController
    def index
      @users = User.order(created_at: :desc, id: :desc)
    end

    def show
      @user = User.find(params.expect(:id))
      @month = selected_month
      @billed_amount = @user.billed_amount(@month)
      @orders = @user.orders.served_in_month(@month).preload(daily_menu: :bento)
                     .merge(DailyMenu.order(:served_on)).order(:id)
    end

    private

    # 対象月は「2026-12」の形で受け取る。形が違う値・存在しない月が送られたら、エラーにせず今月にする
    def selected_month
      month = params[:month].to_s
      return Date.current unless month.match?(/\A\d{4}-\d{2}\z/)

      Date.strptime(month, "%Y-%m")
    rescue Date::Error
      Date.current
    end
  end
end

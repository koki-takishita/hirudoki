class Admin
  class UsersController < Admin::ApplicationController
    def index
      @pagy, @users = pagy(:offset, User.order(created_at: :desc, id: :desc))
    end

    def show
      @user = User.find(params.expect(:id))
      @month = selected_month
      @billed_amount = @user.billed_amount(@month)
      @orders = @user.orders.served_in_month(@month).preload(daily_menu: :bento)
                     .merge(DailyMenu.order(:served_on)).order(:id)
    end

    private

    # 形を先に確かめるのは、Date.strptime が「2026-11abc」「99999-01」も日付として読むため
    def selected_month
      month = params[:month].to_s
      return Date.current unless month.match?(/\A\d{4}-(0[1-9]|1[0-2])\z/)

      Date.strptime(month, "%Y-%m")
    end
  end
end

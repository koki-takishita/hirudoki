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

    # 対象月は「2026-12」の形（年4桁と、01〜12 の月）で受け取る。ほかの値が送られたら、エラーにせず今月にする
    # 形を先に確かめるのは、Date.strptime が「2026-11abc」「99999-01」も日付として読むため
    def selected_month
      month = params[:month].to_s
      return Date.current unless month.match?(/\A\d{4}-(0[1-9]|1[0-2])\z/)

      Date.strptime(month, "%Y-%m")
    end
  end
end

class SubscriptionsController < ApplicationController
  def index
    @subscriptions = current_user.subscriptions.preload(:delivery_area).index_by(&:day_of_week)
  end

  # 曜日は一覧で選んだ行のものを URL で受け取る。月〜金でない曜日を URL に書かれたら、一覧に戻して理由を出す
  def new
    @subscription = current_user.subscriptions.new(day_of_week: params[:day_of_week])
    return if Subscription::DAYS_OF_WEEK.include?(@subscription.day_of_week)

    redirect_to subscriptions_path,
                alert: t("activerecord.errors.models.subscription.attributes.day_of_week.inclusion")
  end

  def create
    @subscription = current_user.subscriptions.new(subscription_params)

    if @subscription.save
      redirect_to subscriptions_path, notice: saved_notice
    else
      render :new, status: :unprocessable_content
    end
  end

  private

  def subscription_params
    params.expect(subscription: %i[day_of_week active bento_type quantity delivery_area_id delivery_address])
  end

  def saved_notice
    day_of_week_name = helpers.day_of_week_name(@subscription.day_of_week)

    if @subscription.active?
      t("subscriptions.saved.active", day_of_week_name: day_of_week_name)
    else
      t("subscriptions.saved.stopped", day_of_week_name: day_of_week_name)
    end
  end
end

class SubscriptionsController < ApplicationController
  def index
    @subscriptions = current_user.subscriptions.preload(:delivery_area).index_by(&:day_of_week)
  end

  def new
    @subscription = current_user.subscriptions.new(day_of_week: params[:day_of_week])
    return reject_day_of_week unless day_of_week_selectable?

    # すでに設定がある曜日（登録のあとにブラウザで戻ったときなど）は、登録の画面を出さずに編集の画面へ移す
    existing = current_user.subscriptions.find_by(day_of_week: @subscription.day_of_week)
    redirect_to edit_subscription_path(existing) if existing
  end

  def edit
    @subscription = current_user.subscriptions.find(params.expect(:id))
  end

  def create
    @subscription = current_user.subscriptions.new(create_params)
    return reject_day_of_week unless day_of_week_selectable?

    if @subscription.save
      redirect_to subscriptions_path, notice: saved_notice
    else
      render :new, status: :unprocessable_content
    end
  end

  def update
    @subscription = current_user.subscriptions.find(params.expect(:id))

    if @subscription.update(update_params)
      redirect_to subscriptions_path, notice: saved_notice
    else
      render :edit, status: :unprocessable_content
    end
  end

  private

  def create_params
    params.expect(subscription: %i[day_of_week active bento_type quantity delivery_area_id delivery_address])
  end

  # 編集では曜日を変えられないので、曜日は受け取らない
  def update_params
    params.expect(subscription: %i[active bento_type quantity delivery_area_id delivery_address])
  end

  def day_of_week_selectable?
    Subscription::DAYS_OF_WEEK.include?(@subscription.day_of_week)
  end

  # 月〜金でない曜日は、登録の画面（見出しが「〇曜日の定期注文」）を出せないので、一覧に戻して理由を出す
  def reject_day_of_week
    redirect_to subscriptions_path,
                alert: t("activerecord.errors.models.subscription.attributes.day_of_week.inclusion")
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

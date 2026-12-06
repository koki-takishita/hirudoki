class Admin
  class DailyMenusController < Admin::ApplicationController
    before_action :set_daily_menu, only: %i[edit update destroy]

    def index
      # 弁当の表示順で並べるので、弁当を JOIN して一緒に読み込む（eager_load）
      @daily_menus = DailyMenu.eager_load(:bento).order(served_on: :desc).merge(Bento.order(:position)).order(:id)
    end

    def new
      @daily_menu = DailyMenu.new
    end

    def edit; end

    def create
      @daily_menu = DailyMenu.new(daily_menu_params)

      if @daily_menu.save
        redirect_to admin_daily_menus_path, notice: t("admin.daily_menus.create.success", **notice_values)
      else
        render :new, status: :unprocessable_content
      end
    end

    def update
      if @daily_menu.update(daily_menu_params)
        redirect_to admin_daily_menus_path, notice: t("admin.daily_menus.update.success", **notice_values)
      else
        render :edit, status: :unprocessable_content
      end
    end

    # 注文がある日別献立は、モデルが削除を止めて理由を返す（課題の 3-7）
    def destroy
      if @daily_menu.destroy
        redirect_to admin_daily_menus_path, notice: t("admin.daily_menus.destroy.success", **notice_values),
                                            status: :see_other
      else
        redirect_to admin_daily_menus_path, alert: @daily_menu.errors.full_messages.to_sentence, status: :see_other
      end
    end

    private

    def set_daily_menu
      @daily_menu = DailyMenu.find(params.expect(:id))
    end

    def daily_menu_params
      params.expect(daily_menu: %i[served_on bento_id capacity])
    end

    def notice_values
      { served_on: l(@daily_menu.served_on, format: :with_weekday), name: @daily_menu.bento.name }
    end
  end
end

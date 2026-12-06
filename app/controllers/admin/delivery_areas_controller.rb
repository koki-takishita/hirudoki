class Admin
  class DeliveryAreasController < Admin::ApplicationController
    before_action :set_delivery_area, only: %i[edit update destroy]

    def index
      @delivery_areas = DeliveryArea.order(:postal_code)
    end

    def new
      @delivery_area = DeliveryArea.new
    end

    def edit; end

    def create
      @delivery_area = DeliveryArea.new(delivery_area_params)

      if @delivery_area.save
        redirect_to admin_delivery_areas_path,
                    notice: t("admin.delivery_areas.create.success", name: @delivery_area.name)
      else
        render :new, status: :unprocessable_content
      end
    end

    def update
      if @delivery_area.update(delivery_area_params)
        redirect_to admin_delivery_areas_path,
                    notice: t("admin.delivery_areas.update.success", name: @delivery_area.name)
      else
        render :edit, status: :unprocessable_content
      end
    end

    # 注文か定期注文設定から参照されている配達エリアは、モデルが削除を止めて理由を返す（課題の 3-7）
    def destroy
      if @delivery_area.destroy
        redirect_to admin_delivery_areas_path,
                    notice: t("admin.delivery_areas.destroy.success", name: @delivery_area.name), status: :see_other
      else
        redirect_to admin_delivery_areas_path, alert: @delivery_area.errors.full_messages.to_sentence,
                                               status: :see_other
      end
    end

    private

    def set_delivery_area
      @delivery_area = DeliveryArea.find(params.expect(:id))
    end

    def delivery_area_params
      params.expect(delivery_area: %i[name postal_code active])
    end
  end
end

class Admin
  class BentosController < Admin::ApplicationController
    before_action :set_bento, only: %i[edit update destroy]

    def index
      # with_attached_image は、縮小した画像の記録（variant_records）まで読み込む。一覧は画像の URL を作るだけで、それを使わない
      @bentos = Bento.includes(image_attachment: :blob).order(:position, :id)
    end

    def new
      @bento = Bento.new
    end

    def edit; end

    def create
      @bento = Bento.new(bento_params)

      if @bento.save
        redirect_to admin_bentos_path, notice: t("admin.bentos.create.success", name: @bento.name)
      else
        render :new, status: :unprocessable_content
      end
    end

    def update
      if @bento.update(bento_params)
        redirect_to admin_bentos_path, notice: t("admin.bentos.update.success", name: @bento.name)
      else
        render :edit, status: :unprocessable_content
      end
    end

    # 削除できない弁当は destroy が false を返すので、結果で出し分ける（destroy! だと例外になり、エラーの画面になる）
    def destroy
      if @bento.destroy
        redirect_to admin_bentos_path, notice: t("admin.bentos.destroy.success", name: @bento.name), status: :see_other
      else
        redirect_to admin_bentos_path, alert: @bento.errors.full_messages.to_sentence, status: :see_other
      end
    end

    private

    def set_bento
      @bento = Bento.find(params.expect(:id))
    end

    def bento_params
      params.expect(bento: %i[name description bento_type price position for_sale image])
    end
  end
end

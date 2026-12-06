class Admin
  class OrderGenerationsController < Admin::ApplicationController
    def new
      @order_generation = OrderGeneration.new
    end

    # 結果を保存するテーブルが無く、移る先のページを作れないので、結果の画面をそのまま返す
    # 再読み込みで生成がもう一度走っても、生成済みの設定はスキップされ、注文は増えない
    def create
      @order_generation = OrderGeneration.new(order_generation_params)

      if @order_generation.run(at: Time.current)
        @generated = true
        render :new
      else
        render :new, status: :unprocessable_content
      end
    end

    private

    def order_generation_params
      params.expect(order_generation: [:target_date])
    end
  end
end

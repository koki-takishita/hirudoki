class Admin
  class SubscriptionOrderGenerationsController < Admin::ApplicationController
    def new
      @subscription_order_generation = SubscriptionOrderGeneration.new
    end

    # 結果を保存するテーブルが無く、移る先のページを作れないので、結果の画面をそのまま返す
    # 再読み込みで生成がもう一度走っても、生成済みの設定はスキップされ、注文は増えない
    def create
      @subscription_order_generation = SubscriptionOrderGeneration.new(subscription_order_generation_params)

      if @subscription_order_generation.generate(at: Time.current)
        @generated = true
        render :new
      else
        render :new, status: :unprocessable_content
      end
    end

    private

    def subscription_order_generation_params
      params.expect(subscription_order_generation: [:target_date])
    end
  end
end

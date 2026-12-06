require_relative "boot"

require "rails"
# Pick the frameworks you want:
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "active_storage/engine"
require "action_controller/railtie"
require "action_mailer/railtie"
require "action_mailbox/engine"
require "action_text/engine"
require "action_view/railtie"
require "action_cable/engine"
# require "rails/test_unit/railtie"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Hirudoki
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # 注文の締切（提供日当日の 10:00）を日本時間で判定する。DB に保存する時刻は UTC のまま
    config.time_zone = "Tokyo"

    config.i18n.default_locale = :ja
    # rails-i18n は、ここに書いた言語の翻訳だけを読み込む（書かないと、100を超える言語をすべて読み込む）
    config.i18n.available_locales = %i[ja en]
    # 項目ごとに、エラー文の頭に項目名を付けるかどうかを ja.yml の format で決められるようにする
    config.active_model.i18n_customize_full_message = true
    # 入力エラーのある欄を、Rails が div（field_with_errors）で包まないようにする
    # 包まれると、ボタン型の選択（.choice）の「選んだラジオボタンの隣の span」に CSS が当たらず、選んだ個数の色が消える
    # エラーのある欄の見た目は、.field:has(.field-error) で付けている
    config.action_view.field_error_proc = proc { |html_tag, _instance| html_tag }
    # config.eager_load_paths << Rails.root.join("extras")

    # Don't generate system test files.
    config.generators.system_tests = nil

    # 使わないファイル（ヘルパー・アセット、view・routing・controller・request の spec）を生成しない
    config.generators do |g|
      g.test_framework :rspec, view_specs: false, helper_specs: false, routing_specs: false,
                               controller_specs: false, request_specs: false
      g.fixture_replacement :factory_bot, dir: "spec/factories"
      g.helper false
      g.assets false
    end
  end
end

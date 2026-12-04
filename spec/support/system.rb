# 画面の大きさはデザインに合わせる。スマホは 390px、管理画面（spec/system/admin/）は PC の 1440px
# ヘッドレスの Chrome は窓の幅を 500px より狭くできないので、窓ではなく Chrome の端末エミュレーションで大きさを決める
# ブラウザは example の間で使い回されるので、毎回指定し直す
module SystemScreenSize
  PHONE = { width: 390, height: 844, mobile: true }.freeze
  ADMIN = { width: 1440, height: 900, mobile: false }.freeze

  def self.for(example)
    example.metadata[:file_path].include?("spec/system/admin/") ? ADMIN : PHONE
  end

  def self.apply(page, width:, height:, mobile:)
    page.driver.browser.execute_cdp(
      "Emulation.setDeviceMetricsOverride", width:, height:, deviceScaleFactor: 1, mobile:
    )
  end
end

# ボタン型の選択は、ラジオボタンを見えなくしてラベルを押させる作りなので、ラベルを押して選ぶ
Capybara.automatic_label_click = true
# 「編集」ボタンなどは、読み上げ用の名前（aria-label「〇〇を編集」）で押す
Capybara.enable_aria_label = true

# Capybara 3.40.0 は、例の後片付け（reset!）の最後に、Chrome へ「全サイト（*）のデータを消す」命令を送る
# Chrome 158 はこの宛先を「URL ではない」と断るので、本文が通った例も後片付けで落ちる
# そのエラーのときだけ、クッキーを消す別の命令に替える（localStorage は消えないが、このアプリは使わない）
# Capybara が直ったら、この module ごと消す
module ResetWithoutWildcardOrigin
  def reset!
    super
  rescue Selenium::WebDriver::Error::InvalidArgumentError => e
    raise unless e.message.include?("is not a valid URL")

    delete_all_cookies
  end
end
Capybara::Selenium::Driver::ChromeDriver.prepend(ResetWithoutWildcardOrigin)

RSpec.configure do |config|
  config.before(:each, type: :system) do |example|
    driven_by :selenium, using: :headless_chrome, screen_size: [1440, 900] do |options|
      # テストのパスワード（password123 など）は漏えいリストに載っているので、ログインのあとに Chrome が
      # 「パスワードが漏えいしています」のダイアログを出す。headless では見えないまま入力を全部止め、system spec がときどき落ちる
      options.add_preference("profile.password_manager_leak_detection", false)
    end
    SystemScreenSize.apply(page, **SystemScreenSize.for(example))
  end
end

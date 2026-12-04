# テストの日時は固定値にする（docs/style.md 1-6）ので、どの spec でも travel_to を使えるようにする
RSpec.configure do |config|
  config.include ActiveSupport::Testing::TimeHelpers
end

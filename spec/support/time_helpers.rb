# テストの日時は固定値にするので、どの spec でも travel_to を使えるようにする
RSpec.configure do |config|
  config.include ActiveSupport::Testing::TimeHelpers
end

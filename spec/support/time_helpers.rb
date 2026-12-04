# 日時を固定して確かめる（travel_to）。テストの日時は固定値にする（docs/style.md 1-6、参考書1.11）
RSpec.configure do |config|
  config.include ActiveSupport::Testing::TimeHelpers
end

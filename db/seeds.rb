# 何回流しても同じ結果になるように書く（本番では、シードを変えたときだけ手で流す）

# 管理者。画面からは作らないので、ここで用意する。メールアドレスとパスワードは README の「テストアカウント」と同じ
Admin.find_or_create_by!(email: "admin@example.com") do |admin|
  admin.name = "管理者"
  admin.password = "meV>4Eg~v490pddb=CQZ"
end

# 利用者のテストアカウント。メールアドレスとパスワードは README の「テストアカウント」と同じ
User.find_or_create_by!(email: "user@example.com") do |user|
  user.name = "山田 太郎"
  user.password = "aQkjBkjpXKn8"
  user.phone_number = "09012345678"
end

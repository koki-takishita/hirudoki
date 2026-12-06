# 何回流しても同じ結果になるように書く（本番では、シードを変えたときだけ手で流す）

# 管理者。画面からは作らないので、ここで用意する。メールアドレスとパスワードは README の「テストアカウント」と同じ
Admin.find_or_create_by!(email: "admin@example.com") do |admin|
  admin.name = "管理者"
  admin.password = "meV>4Eg~v490pddb=CQZ"
end

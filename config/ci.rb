# Run using bin/ci

CI.run do
  step "Setup", "bin/setup --skip-server"
  # テスト用の DB はスキーマから作り直す。bin/setup の db:prepare は DB を新しく作ると seeds を流すので、
  # CI（RAILS_ENV=test）ではテスト用の DB に開発用のデータが入ってしまうため
  step "Setup: test DB", "bin/rails db:test:prepare"

  # 書き方のチェック（.rubocop.yml、.stylelintrc.json）
  step "Style: Ruby", "bin/rubocop"
  step "Style: CSS", "npm ci --silent --no-audit --no-fund && npx stylelint 'app/assets/stylesheets/**/*.css'"

  # テスト
  step "Tests: RSpec", "bundle exec rspec"

  step "Security: Gem audit", "bin/bundler-audit"
  step "Security: Importmap vulnerability audit", "bin/importmap audit"
  step "Security: Brakeman code analysis", "bin/brakeman --quiet --no-pager --exit-on-warn --exit-on-error"

  # Optional: set a green GitHub commit status to unblock PR merge.
  # Requires the `gh` CLI and `gh extension install basecamp/gh-signoff`.
  # if success?
  #   step "Signoff: All systems go. Ready for merge and deploy.", "gh signoff"
  # else
  #   failure "Signoff: CI failed. Do not merge or deploy.", "Fix the issues and try again."
  # end
end

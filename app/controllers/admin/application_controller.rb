class Admin
  class ApplicationController < ::ApplicationController
    layout "admin"

    # 管理画面は、利用者のログインではなく、管理者のログイン（require_admin_login）で守る
    allow_unauthenticated_access
    before_action :require_admin_login

    private

    def current_admin
      return @current_admin if defined?(@current_admin)

      @current_admin = Admin.find_by(id: session[:admin_id])
    end

    def require_admin_login
      return if current_admin

      redirect_to new_admin_session_path, alert: t("admin.sessions.login_required")
    end

    # URL の日付（「2026-12-03」の形）を読む。ほかの形・存在しない日付（2026-02-30）は nil を返す
    # 読めないときにどうするか（今日にする・絞り込まない）は、画面ごとに決める
    def date_from_param(value)
      match = value.to_s.match(/\A(\d{4})-(\d{2})-(\d{2})\z/)
      return if match.nil?

      year, month, day = match.captures.map(&:to_i)
      Date.new(year, month, day) if Date.valid_date?(year, month, day)
    end
  end
end

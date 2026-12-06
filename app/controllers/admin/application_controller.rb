class Admin
  class ApplicationController < ::ApplicationController
    layout "admin"

    before_action :require_admin_login
    helper_method :current_admin

    private

    def current_admin
      return @current_admin if defined?(@current_admin)

      @current_admin = Admin.find_by(id: session[:admin_id])
    end

    def require_admin_login
      return if current_admin

      redirect_to new_admin_session_path, alert: t("admin.sessions.login_required")
    end
  end
end

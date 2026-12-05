class Admin
  class SessionsController < Admin::ApplicationController
    layout "admin_login"

    skip_before_action :require_admin_login, only: %i[new create]

    def new; end

    def create
      credentials = params.expect(admin: %i[email password])
      # キーを1つずつ渡す。片方が無いリクエストでも、例外にせずログインの失敗として扱うため
      admin = Admin.authenticate_by(email: credentials[:email], password: credentials[:password])

      if admin
        log_in(admin)
        redirect_to admin_root_path, notice: t("admin.sessions.create.success")
      else
        @email = credentials[:email]
        flash.now[:alert] = t("admin.sessions.create.failure")
        render :new, status: :unprocessable_content
      end
    end

    def destroy
      session.delete(:admin_id)
      redirect_to new_admin_session_path, notice: t("admin.sessions.destroy.success"), status: :see_other
    end

    private

    def log_in(admin)
      # ログインの前から使われていたセッションを引き継がない（セッションの乗っ取りを防ぐ）
      reset_session
      session[:admin_id] = admin.id
    end
  end
end

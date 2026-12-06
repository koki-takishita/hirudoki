class Admin
  class SessionsController < Admin::ApplicationController
    layout "admin_login"

    skip_before_action :require_admin_login, only: %i[new create]

    def new; end

    def create
      credentials = params.expect(admin: %i[email password])
      admin = authenticate(credentials)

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

    # キーを1つずつ渡し、パスワードは文字列にする。片方が無い・パスワードが文字列でない（数値など）リクエストでも、
    # 例外にせずログインの失敗として扱うため
    def authenticate(credentials)
      Admin.authenticate_by(email: credentials[:email], password: credentials[:password].to_s)
    end

    def log_in(admin)
      user_id = session[:user_id]
      # ログインの前から使われていたセッションを引き継がない（セッションの乗っ取りを防ぐ）
      reset_session
      # 同じブラウザの利用者のログインは外さない
      session[:user_id] = user_id
      session[:admin_id] = admin.id
    end
  end
end

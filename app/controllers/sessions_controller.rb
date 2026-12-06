class SessionsController < ApplicationController
  allow_unauthenticated_access only: %i[new create]

  def new; end

  def create
    credentials = params.expect(user: %i[email password])
    user = authenticate(credentials)

    if user
      log_in(user)
      redirect_to after_login_path, notice: t("sessions.create.success")
    else
      @email = credentials[:email]
      flash.now[:alert] = t("sessions.create.failure")
      render :new, status: :unprocessable_content
    end
  end

  def destroy
    session.delete(:user_id)
    redirect_to new_session_path, notice: t("sessions.destroy.success"), status: :see_other
  end

  private

  # キーを1つずつ渡し、パスワードは文字列にする。片方が無い・パスワードが文字列でない（数値など）リクエストでも、
  # 例外にせずログインの失敗として扱うため
  def authenticate(credentials)
    User.authenticate_by(email: credentials[:email], password: credentials[:password].to_s)
  end
end

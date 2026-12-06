class UsersController < ApplicationController
  allow_unauthenticated_access only: %i[new create]

  def new
    @user = User.new
  end

  def create
    @user = User.new(user_params)

    if @user.save
      log_in(@user)
      redirect_to after_login_path, notice: t("users.create.success")
    else
      render :new, status: :unprocessable_content
    end
  end

  private

  # パスワードは文字列にする。文字列でない（数値など）手で作ったリクエストでも、例外にせず入力エラーとして扱うため
  def user_params
    attributes = params.expect(user: %i[name email password phone_number])
    attributes.merge(password: attributes[:password].to_s)
  end
end

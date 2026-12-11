class UsersController < ApplicationController
  allow_unauthenticated_access only: %i[new create]

  def new
    @user = User.new
  end

  # edit・update では current_user とは別のオブジェクトにする。保存に失敗したとき、入力した値が current_user に残らないように
  def edit
    @user = User.find(current_user.id)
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

  def update
    @user = User.find(current_user.id)

    if @user.update(update_params)
      redirect_to mypage_path, notice: t("users.update.success")
    else
      render :edit, status: :unprocessable_content
    end
  end

  private

  # パスワードは文字列にする。文字列でない（数値など）手で作ったリクエストでも、例外にせず入力エラーとして扱うため
  def user_params
    attributes = params.expect(user: %i[name email password phone_number])
    attributes.merge(password: attributes[:password].to_s)
  end

  def update_params
    params.expect(user: %i[name phone_number])
  end
end

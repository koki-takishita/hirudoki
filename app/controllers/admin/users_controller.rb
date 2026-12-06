class Admin
  class UsersController < Admin::ApplicationController
    def index
      @users = User.order(created_at: :desc, id: :desc)
    end

    def show
      @user = User.find(params.expect(:id))
    end
  end
end

class AccountsController < ApplicationController
  before_action :set_user

  def show
  end

  def update
    Accounts::Update.call(user: @user, name: params.expect(user: :name)[:name])

    if @user.errors.none?
      redirect_to account_path, notice: "Your name is saved."
    else
      render :show, status: :unprocessable_entity
    end
  end

  private
    def set_user
      @user = User.find(Current.user.id)
    end
end

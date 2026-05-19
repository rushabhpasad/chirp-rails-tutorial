class UsersController < ApplicationController
  allow_unauthenticated_access only: %i[ new create show ]
  before_action :set_user_from_username, only: :show

  def new
    @user = User.new
  end

  def create
    @user = User.new(sign_up_params)
    if @user.save
      start_new_session_for @user
      redirect_to root_path, notice: "Welcome to Chirp, @#{@user.username}!"
    else
      render :new, status: :unprocessable_entity
    end
  end

  def show
    # @user comes from set_user_from_username.
    # Phase 2 will load @user.posts here.
  end

  def edit
    @user = Current.user
  end

  def update
    @user = Current.user
    if @user.update(settings_params)
      redirect_to settings_path, notice: "Settings saved."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private

  def set_user_from_username
    @user = User.find_by!(username: params[:username].downcase)
  end

  def sign_up_params
    params.require(:user).permit(:email_address, :username, :password, :password_confirmation, :bio)
  end

  def settings_params
    params.require(:user).permit(:username, :bio)
  end
end

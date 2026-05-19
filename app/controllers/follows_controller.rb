class FollowsController < ApplicationController
  before_action :set_target

  def create
    Current.user.follow(@target)
    redirect_back_to_profile notice: "Following @#{@target.username}."
  end

  def destroy
    Current.user.unfollow(@target)
    redirect_back_to_profile notice: "Unfollowed @#{@target.username}."
  end

  private

  def set_target
    @target = User.find(params[:user_id])
  end

  def redirect_back_to_profile(**flash_opts)
    redirect_back fallback_location: profile_path(username: @target.username), **flash_opts
  end
end

class LikesController < ApplicationController
  before_action :set_likeable

  def create
    Current.user.likes.find_or_create_by!(likeable: @likeable)
    redirect_back_to_likeable
  end

  def destroy
    Current.user.likes.find_by(likeable: @likeable)&.destroy
    redirect_back_to_likeable
  end

  private

  # Polymorphic dispatch: figure out the parent resource from the URL params.
  # Routes:   POST /posts/:post_id/like   →  params[:post_id]
  #           POST /comments/:comment_id/like → params[:comment_id]
  def set_likeable
    @likeable =
      if params[:post_id]
        Post.find(params[:post_id])
      elsif params[:comment_id]
        Comment.find(params[:comment_id])
      end
  end

  def redirect_back_to_likeable
    fallback = case @likeable
               when Post    then post_path(@likeable)
               when Comment then post_path(@likeable.post)
               else              root_path
               end
    redirect_back fallback_location: fallback
  end
end

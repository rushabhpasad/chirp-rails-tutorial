class CommentsController < ApplicationController
  before_action :set_post
  before_action :set_comment, only: :destroy

  def create
    @comment = @post.comments.build(comment_params.merge(user: Current.user))
    if @comment.save
      redirect_to post_path(@post), notice: "Comment posted."
    else
      # Re-render the post show page with the failed comment so errors display.
      @comments = @post.comments.recent.includes(:user)
      render "posts/show", status: :unprocessable_entity
    end
  end

  def destroy
    @comment.destroy
    redirect_to post_path(@post), notice: "Comment deleted.", status: :see_other
  end

  private

  def set_post
    @post = Post.find(params[:post_id])
  end

  def set_comment
    # Scoping through Current.user.comments means a user can only ever delete
    # their own comments — no IDOR even on a stale URL.
    @comment = Current.user.comments.find(params[:id])
  end

  def comment_params
    params.require(:comment).permit(:body)
  end
end

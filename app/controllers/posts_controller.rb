class PostsController < ApplicationController
  allow_unauthenticated_access only: %i[ index show ]
  before_action :set_post, only: :destroy

  def index
    @post  = Post.new                              # for the composer form
    @posts = timeline_posts.recent.with_author.limit(50)
  end

  def show
    @post     = Post.with_author.find(params[:id])
    @comments = @post.comments.recent.includes(:user)
    @comment  = Comment.new                        # for the comment form
  end

  def create
    @post = Current.user.posts.build(post_params)
    if @post.save
      redirect_to root_path, notice: "Posted."
    else
      @posts = timeline_posts.recent.with_author.limit(50)
      render "posts/index", status: :unprocessable_entity
    end
  end

  def destroy
    @post.destroy
    redirect_to root_path, notice: "Post deleted.", status: :see_other
  end

  private

  def set_post
    @post = Current.user.posts.find(params[:id])   # scopes the lookup — can't delete others' posts
  end

  def post_params
    params.require(:post).permit(:body)
  end

  # Signed-in: posts from people you follow + your own.
  # Signed-out: everything (so the homepage isn't an empty screen for visitors).
  def timeline_posts
    if authenticated?
      Post.from_users(Current.user.timeline_user_ids)
    else
      Post.all
    end
  end
end

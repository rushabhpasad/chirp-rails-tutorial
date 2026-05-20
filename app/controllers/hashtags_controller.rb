class HashtagsController < ApplicationController
  allow_unauthenticated_access only: :show

  def show
    @hashtag = Hashtag.lookup(params[:name]) or raise ActiveRecord::RecordNotFound
    @posts   = @hashtag.posts.recent.with_author.limit(100)
  end
end

class HashtagsController < ApplicationController
  allow_unauthenticated_access only: :show

  # Renders even when no posts use this hashtag yet — keeps comment-body hashtag
  # links from 404'ing, and lets URL-typed hashtags show an honest "no posts"
  # state. The name format constraint in routes.rb prevents arbitrary URLs.
  def show
    name = params[:name].to_s.downcase
    @hashtag = Hashtag.find_or_initialize_by(name: name)
    @posts   = @hashtag.persisted? ? @hashtag.posts.recent.with_author.limit(100) : Post.none
  end
end

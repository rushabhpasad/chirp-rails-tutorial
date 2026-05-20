require "test_helper"

class LikesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @alice   = users(:one)
    @bob     = users(:two)
    @post    = posts(:bobs_post)            # NOT already liked by alice
    @comment = comments(:bobs_comment_on_alices_hello)
  end

  test "POST requires authentication" do
    post post_like_path(@post)
    assert_redirected_to new_session_path
  end

  test "authenticated user can like a Post" do
    sign_in_as @alice
    assert_difference -> { Like.count }, +1 do
      post post_like_path(@post)
    end
    assert @alice.reload.liked?(@post)
  end

  test "liking a post twice is idempotent" do
    sign_in_as @alice
    post post_like_path(@post)
    assert_no_difference -> { Like.count } do
      post post_like_path(@post)
    end
  end

  test "DELETE unlikes a Post" do
    sign_in_as @alice
    @alice.likes.create!(likeable: @post)
    assert_difference -> { Like.count }, -1 do
      delete post_like_path(@post)
    end
    assert_not @alice.reload.liked?(@post)
  end

  test "authenticated user can like a Comment" do
    sign_in_as @alice
    assert_difference -> { Like.count }, +1 do
      post comment_like_path(@comment)
    end
    assert @alice.reload.liked?(@comment)
  end

  test "DELETE unlikes a Comment" do
    sign_in_as @alice
    @alice.likes.create!(likeable: @comment)
    assert_difference -> { Like.count }, -1 do
      delete comment_like_path(@comment)
    end
  end
end

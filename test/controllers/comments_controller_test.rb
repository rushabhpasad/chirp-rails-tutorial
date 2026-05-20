require "test_helper"

class CommentsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:one)
    @bob   = users(:two)
    @post  = posts(:alices_hello)
  end

  test "POST requires authentication" do
    post post_comments_path(@post), params: { comment: { body: "Hi" } }
    assert_redirected_to new_session_path
  end

  test "authenticated user can comment on any post" do
    sign_in_as @bob
    assert_difference -> { Comment.count }, +1 do
      post post_comments_path(@post), params: { comment: { body: "Nice!" } }
    end
    assert_redirected_to post_path(@post)
  end

  test "invalid comment re-renders post show with errors" do
    sign_in_as @bob
    assert_no_difference -> { Comment.count } do
      post post_comments_path(@post), params: { comment: { body: "" } }
    end
    assert_response :unprocessable_entity
  end

  test "user can delete their own comment" do
    sign_in_as @alice
    target = comments(:alices_comment_on_bobs_post)
    assert_difference -> { Comment.count }, -1 do
      delete post_comment_path(target.post, target)
    end
    assert_redirected_to post_path(target.post)
  end

  test "user cannot delete another user's comment" do
    sign_in_as @alice
    target = comments(:bobs_comment_on_alices_hello)
    assert_no_difference -> { Comment.count } do
      delete post_comment_path(target.post, target)
    end
    assert_response :not_found
  end
end

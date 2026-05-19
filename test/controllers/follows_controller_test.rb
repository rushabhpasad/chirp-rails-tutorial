require "test_helper"

class FollowsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:one)
    @bob   = users(:two)
  end

  test "POST requires authentication" do
    post user_follow_path(user_id: @bob.id)
    assert_redirected_to new_session_path
  end

  test "authenticated user can follow another user" do
    carol = User.create!(username: "carol", email_address: "carol@example.com",
                         password: "secret123", password_confirmation: "secret123")
    sign_in_as @alice

    assert_difference -> { Follow.count }, +1 do
      post user_follow_path(user_id: carol.id), headers: { "HTTP_REFERER" => profile_path(username: carol.username) }
    end
    assert_redirected_to profile_path(username: carol.username)
    assert @alice.reload.following?(carol)
  end

  test "following the same user twice is idempotent" do
    sign_in_as @alice
    assert_no_difference -> { Follow.count } do
      post user_follow_path(user_id: @bob.id)   # fixture already has this
    end
  end

  test "following self does nothing" do
    sign_in_as @alice
    assert_no_difference -> { Follow.count } do
      post user_follow_path(user_id: @alice.id)
    end
  end

  test "DELETE unfollows" do
    sign_in_as @alice
    assert_difference -> { Follow.count }, -1 do
      delete user_follow_path(user_id: @bob.id)
    end
    assert_not @alice.reload.following?(@bob)
  end
end

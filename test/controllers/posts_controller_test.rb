require "test_helper"

class PostsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:one)
    @bob   = users(:two)
  end

  test "GET / works for signed-out visitors and lists posts" do
    get root_path
    assert_response :success
    assert_select "article", minimum: 1                # at least one post rendered
    assert_select "form[action=?]", posts_path, count: 0  # no composer for signed-out
  end

  test "GET / shows the composer when signed in" do
    sign_in_as @alice
    get root_path
    assert_response :success
    assert_select "form[action=?]", posts_path, count: 1
  end

  test "POST /posts requires authentication" do
    post posts_path, params: { post: { body: "Hi" } }
    assert_redirected_to new_session_path
  end

  test "authenticated user can create a post" do
    sign_in_as @alice
    assert_difference -> { Post.count }, +1 do
      post posts_path, params: { post: { body: "My first chirp!" } }
    end
    assert_redirected_to root_path
    assert_equal "My first chirp!", @alice.posts.recent.first.body
  end

  test "invalid post re-renders the timeline with errors" do
    sign_in_as @alice
    assert_no_difference -> { Post.count } do
      post posts_path, params: { post: { body: "" } }
    end
    assert_response :unprocessable_entity
    assert_select "div[role=alert], div.bg-red-50", minimum: 1
  end

  test "user can delete their own post" do
    sign_in_as @alice
    target = posts(:alices_hello)
    assert_difference -> { Post.count }, -1 do
      delete post_path(target)
    end
    assert_redirected_to root_path
  end

  test "user cannot delete another user's post" do
    sign_in_as @alice
    target = posts(:bobs_post)
    assert_no_difference -> { Post.count } do
      delete post_path(target)
    end
    assert_response :not_found
  end

  test "profile page lists only that user's posts" do
    get profile_path(username: @alice.username)
    assert_response :success
    assert_select "article p", text: "Hello, world!"
    assert_select "article p", text: "Just shipped a thing 🚀", count: 0
  end

  test "signed-in timeline only shows posts from followed users + self" do
    # carol has a post but alice doesn't follow her
    carol = User.create!(username: "carol", email_address: "carol@example.com",
                         password: "secret123", password_confirmation: "secret123")
    carol.posts.create!(body: "Carol's post (should be hidden from alice).")

    sign_in_as @alice
    get root_path
    assert_response :success
    # alice has own posts + bob's (fixture follow), but not carol's
    assert_select "article p", text: "Hello, world!", minimum: 1            # alice's
    assert_select "article p", text: "Just shipped a thing 🚀", minimum: 1   # bob's
    assert_select "article p", text: /Carol's post/, count: 0
  end

  test "signed-out timeline shows all posts" do
    carol = User.create!(username: "carol", email_address: "carol@example.com",
                         password: "secret123", password_confirmation: "secret123")
    carol.posts.create!(body: "Carol's public post.")

    get root_path
    assert_response :success
    assert_select "article p", text: "Carol's public post.", minimum: 1
  end
end

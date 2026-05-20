require "test_helper"

class UsersControllerTest < ActionDispatch::IntegrationTest
  setup { @alice = users(:one) } # username: alice, see test/fixtures/users.yml

  test "GET /sign_up renders the form for unauthenticated visitors" do
    get sign_up_path
    assert_response :success
    assert_select "form[action=?]", sign_up_path
    assert_select "input[name='user[username]']"
    assert_select "input[name='user[email_address]']"
    assert_select "input[name='user[password]']"
  end

  test "POST /sign_up creates a user and starts a session" do
    assert_difference -> { User.count }, +1 do
      post sign_up_path, params: {
        user: {
          username:              "newbie",
          email_address:         "newbie@example.com",
          password:               "secret123",
          password_confirmation:  "secret123",
          bio:                    "Hi!"
        }
      }
    end
    assert_redirected_to root_path
    follow_redirect!
    assert_response :success

    # Session cookie should be set
    assert cookies["session_id"].present?, "expected session_id cookie after sign-up"
  end

  test "POST /sign_up re-renders form with errors when invalid" do
    assert_no_difference -> { User.count } do
      post sign_up_path, params: {
        user: {
          username:              "x",                # too short
          email_address:         "bad",              # invalid email
          password:               "secret123",
          password_confirmation:  "secret123"
        }
      }
    end
    assert_response :unprocessable_entity
  end

  test "GET /@username shows the public profile" do
    get profile_path(username: @alice.username)
    assert_response :success
    assert_select "h1", "@#{@alice.username}"
  end

  test "GET /@unknown returns 404" do
    get profile_path(username: "ghost")
    assert_response :not_found
  end

  test "GET /settings requires authentication" do
    get settings_path
    assert_redirected_to new_session_path
  end

  test "authenticated user can update their bio" do
    sign_in_as @alice
    patch settings_path, params: { user: { username: @alice.username, bio: "Updated bio." } }
    assert_redirected_to settings_path
    assert_equal "Updated bio.", @alice.reload.bio
  end

  test "authenticated user can attach an avatar" do
    sign_in_as @alice
    file = fixture_file_upload("avatar.png", "image/png")
    patch settings_path, params: { user: { username: @alice.username, avatar: file } }
    assert_redirected_to settings_path
    assert @alice.reload.avatar.attached?
    assert_equal "avatar.png", @alice.avatar.filename.to_s
  end

  test "rejects avatar with disallowed content type" do
    sign_in_as @alice
    txt = fixture_file_upload("not_an_image.txt", "text/plain")
    patch settings_path, params: { user: { username: @alice.username, avatar: txt } }
    assert_response :unprocessable_entity
    assert_not @alice.reload.avatar.attached?
  end
end

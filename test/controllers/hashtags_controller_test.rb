require "test_helper"

class HashtagsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:one)
  end

  test "GET /tags/:name renders posts containing that hashtag" do
    # The parser callback links new posts to hashtags automatically.
    @alice.posts.create!(body: "Trying out #ruby today")
    get hashtag_path(name: "ruby")
    assert_response :success
    assert_select "h1", "#ruby"
    assert_select "article p", text: /Trying out/
  end

  test "GET /tags/unknown still renders with empty state (so comment-only hashtags don't 404)" do
    get hashtag_path(name: "doesnotexist")
    assert_response :success
    assert_select "h1", "#doesnotexist"
    assert_select "article", count: 0
  end

  test "lookup is case-insensitive" do
    @alice.posts.create!(body: "Loving #JavaScript")
    get hashtag_path(name: "JavaScript")     # mixed-case in URL
    assert_response :success
    assert_select "h1", "#javascript"        # stored downcased
  end
end

require "test_helper"

class PostTest < ActiveSupport::TestCase
  setup do
    @alice = users(:one)
  end

  test "is invalid without a body" do
    post = Post.new(user: @alice, body: "")
    assert_not post.valid?
    assert_includes post.errors.attribute_names, :body
  end

  test "is invalid without a user" do
    post = Post.new(body: "Hi")
    assert_not post.valid?
    assert_includes post.errors.attribute_names, :user
  end

  test "rejects bodies over #{Post::MAX_BODY_LENGTH} characters" do
    post = Post.new(user: @alice, body: "a" * (Post::MAX_BODY_LENGTH + 1))
    assert_not post.valid?
    assert_includes post.errors.attribute_names, :body
  end

  test "strips whitespace from body via normalizer" do
    post = Post.new(user: @alice, body: "   hello   ")
    assert_equal "hello", post.body
  end

  test "recent scope orders by created_at desc" do
    ordered = Post.recent.pluck(:created_at)
    assert_equal ordered.sort.reverse, ordered
  end

  test "from_users scope filters by user_id" do
    bob_ids = Post.from_users([users(:two).id]).pluck(:user_id).uniq
    assert_equal [users(:two).id], bob_ids
  end

  test "destroying a user destroys their posts" do
    user = User.create!(username: "doomed", email_address: "doomed@example.com",
                        password: "secret123", password_confirmation: "secret123")
    user.posts.create!(body: "Goodbye world.")

    assert_difference -> { Post.count }, -1 do
      user.destroy
    end
  end

  # --- Hashtag parser callback ---

  test "after_create_commit parses #hashtags out of body" do
    post = @alice.posts.create!(body: "Loving #Ruby and #Rails 8 #rails")
    assert_equal %w[ rails ruby ], post.hashtags.pluck(:name).sort
  end

  test "existing hashtag is reused, not duplicated" do
    Hashtag.create!(name: "ruby")
    assert_no_difference -> { Hashtag.count } do
      @alice.posts.create!(body: "Another #ruby post")
    end
  end

  test "body without hashtags creates none" do
    assert_no_difference -> { Hashtag.count } do
      @alice.posts.create!(body: "Nothing tagged here.")
    end
  end

  test "non-hashtag # patterns are not picked up" do
    # mid-word # (like c#) should not match.
    post = @alice.posts.create!(body: "I program in c#sharp languages")
    assert_empty post.hashtags
  end
end

require "test_helper"

class CommentTest < ActiveSupport::TestCase
  setup do
    @alice = users(:one)
    @post  = posts(:alices_hello)
  end

  test "is invalid without a body" do
    c = Comment.new(user: @alice, post: @post, body: "")
    assert_not c.valid?
    assert_includes c.errors.attribute_names, :body
  end

  test "is invalid without a user" do
    c = Comment.new(post: @post, body: "Hi")
    assert_not c.valid?
    assert_includes c.errors.attribute_names, :user
  end

  test "is invalid without a post" do
    c = Comment.new(user: @alice, body: "Hi")
    assert_not c.valid?
    assert_includes c.errors.attribute_names, :post
  end

  test "rejects bodies over #{Comment::MAX_BODY_LENGTH} chars" do
    c = Comment.new(user: @alice, post: @post, body: "a" * 281)
    assert_not c.valid?
  end

  test "strips body via normalizer" do
    c = Comment.new(user: @alice, post: @post, body: "  hello  ")
    assert_equal "hello", c.body
  end

  test "destroying post destroys comments" do
    post = @alice.posts.create!(body: "throwaway")
    post.comments.create!(user: @alice, body: "to be destroyed")

    assert_difference -> { Comment.count }, -1 do
      post.destroy
    end
  end
end

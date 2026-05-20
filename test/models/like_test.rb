require "test_helper"

class LikeTest < ActiveSupport::TestCase
  setup do
    @alice   = users(:one)
    @bob     = users(:two)
    @post    = posts(:alices_hello)
    @comment = comments(:alices_comment_on_bobs_post)
  end

  test "can like a Post (polymorphic likeable)" do
    like = Like.new(user: @alice, likeable: @post)
    assert_not like.persisted?
    assert like.valid?, like.errors.full_messages.to_sentence
  end

  test "can like a Comment (polymorphic likeable)" do
    like = Like.new(user: @bob, likeable: @comment)
    assert like.valid?, like.errors.full_messages.to_sentence
  end

  test "rejects duplicate like by same user on same target" do
    Like.create!(user: @alice, likeable: @post)
    dup = Like.new(user: @alice, likeable: @post)
    assert_not dup.valid?
    assert_includes dup.errors.attribute_names, :user_id
  end

  test "same user can like a Post and a Comment with the same id" do
    # The point of polymorphic: (user_id, type, id) must be unique together,
    # not (user_id, id). Build fresh records so any same-id collision would
    # have to bypass the type column.
    target_post    = @bob.posts.create!(body: "fresh post")
    target_comment = target_post.comments.create!(user: @bob, body: "fresh comment")

    Like.create!(user: @alice, likeable: target_post)
    other = Like.new(user: @alice, likeable: target_comment)
    assert other.valid?, other.errors.full_messages.to_sentence
  end

  test "polymorphic columns are populated correctly" do
    like = Like.create!(user: @alice, likeable: @post)
    assert_equal "Post", like.likeable_type
    assert_equal @post.id, like.likeable_id
  end

  test "destroying a Post destroys its likes" do
    target = @bob.posts.create!(body: "doomed")
    @alice.likes.create!(likeable: target)

    assert_difference -> { Like.count }, -1 do
      target.destroy
    end
  end
end

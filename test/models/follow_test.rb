require "test_helper"

class FollowTest < ActiveSupport::TestCase
  setup do
    @alice = users(:one)
    @bob   = users(:two)
  end

  test "valid with distinct follower and followed" do
    f = Follow.new(follower: @bob, followed: @alice)
    assert f.valid?, f.errors.full_messages.to_sentence
  end

  test "rejects duplicate (follower, followed) pair" do
    dup = Follow.new(follower: @alice, followed: @bob)   # fixture already has this
    assert_not dup.valid?
    assert_includes dup.errors.attribute_names, :follower_id
  end

  test "rejects self-follow" do
    f = Follow.new(follower: @alice, followed: @alice)
    assert_not f.valid?
    assert_includes f.errors[:base], "can't follow yourself"
  end

  test "follower and followed both reference User" do
    f = follows(:alice_follows_bob)
    assert_equal @alice, f.follower
    assert_equal @bob,   f.followed
  end
end

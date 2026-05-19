require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "downcases and strips email_address" do
    user = User.new(email_address: " DOWNCASED@EXAMPLE.COM ")
    assert_equal "downcased@example.com", user.email_address
  end

  test "downcases and strips username" do
    user = User.new(username: " ADA ")
    assert_equal "ada", user.username
  end

  test "strips bio and nils out blank values" do
    assert_nil User.new(bio: "   ").bio
    assert_equal "Hello", User.new(bio: "  Hello  ").bio
  end

  test "requires username, email, password" do
    user = User.new
    assert_not user.valid?
    assert_includes user.errors.attribute_names, :username
    assert_includes user.errors.attribute_names, :email_address
    assert_includes user.errors.attribute_names, :password
  end

  test "rejects invalid username formats" do
    %w[ a ab user-with-dash user.with.dot has\ space "way_too_long_for_anyone_to_use" ].each do |bad|
      user = build_user(username: bad)
      assert_not user.valid?, "expected #{bad.inspect} to be invalid"
      assert_includes user.errors.attribute_names, :username
    end
  end

  test "accepts a valid username" do
    user = build_user(username: "ada_lovelace_99")
    assert user.valid?, user.errors.full_messages.to_sentence
  end

  test "enforces unique usernames (case-insensitive via normalization)" do
    build_user(username: "ada").save!
    dup = build_user(username: "ADA", email_address: "different@example.com")
    assert_not dup.valid?
    assert_includes dup.errors.attribute_names, :username
  end

  test "rejects bios over 280 characters" do
    user = build_user(bio: "a" * 281)
    assert_not user.valid?
    assert_includes user.errors.attribute_names, :bio
  end

  # --- Follow helpers ---

  test "follow creates a Follow row and is idempotent" do
    alice = users(:one)
    carol = build_user(username: "carol", email_address: "carol@example.com").tap(&:save!)

    assert_difference -> { Follow.count }, +1 do
      alice.follow(carol)
    end
    assert_no_difference -> { Follow.count } do
      alice.follow(carol)   # idempotent — find_or_create_by!
    end
    assert alice.following?(carol)
  end

  test "follow ignores attempts to follow self" do
    alice = users(:one)
    assert_no_difference -> { Follow.count } do
      alice.follow(alice)
    end
  end

  test "unfollow removes the Follow row" do
    alice = users(:one)
    bob   = users(:two)   # fixture: alice already follows bob

    assert alice.following?(bob)
    assert_difference -> { Follow.count }, -1 do
      alice.unfollow(bob)
    end
    assert_not alice.following?(bob)
  end

  test "timeline_user_ids includes followed users + self" do
    alice = users(:one)
    bob   = users(:two)
    assert_includes alice.timeline_user_ids, alice.id
    assert_includes alice.timeline_user_ids, bob.id
  end

  private

  def build_user(attrs = {})
    User.new({
      username:               "valid_user",
      email_address:          "valid@example.com",
      password:               "secret123",
      password_confirmation:  "secret123"
    }.merge(attrs))
  end
end

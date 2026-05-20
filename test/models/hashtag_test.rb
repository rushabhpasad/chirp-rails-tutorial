require "test_helper"

class HashtagTest < ActiveSupport::TestCase
  test "name is downcased and stripped by normalizer" do
    h = Hashtag.new(name: "  Linux  ")
    assert_equal "linux", h.name
  end

  test "leading # is stripped from name" do
    h = Hashtag.new(name: "#Rails")
    assert_equal "rails", h.name
  end

  test "name uniqueness is enforced (case-insensitive via normalizer)" do
    Hashtag.create!(name: "ruby")
    dup = Hashtag.new(name: "RUBY")
    assert_not dup.valid?
  end

  test ".lookup finds by raw name (with or without #)" do
    Hashtag.create!(name: "rails")
    assert_equal "rails", Hashtag.lookup("rails").name
    assert_equal "rails", Hashtag.lookup("Rails").name
    assert_equal "rails", Hashtag.lookup("#rails").name
    assert_nil Hashtag.lookup("nope")
  end
end

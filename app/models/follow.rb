class Follow < ApplicationRecord
  # Two belongs_to to the SAME table. Rails needs class_name because the
  # association name (:follower / :followed) doesn't match a Follower / Followed class.
  belongs_to :follower, class_name: "User"
  belongs_to :followed, class_name: "User"

  validates :follower_id, uniqueness: { scope: :followed_id }
  validate  :prevent_self_follow

  private

  def prevent_self_follow
    errors.add(:base, "can't follow yourself") if follower_id == followed_id
  end
end

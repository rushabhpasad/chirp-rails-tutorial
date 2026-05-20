class Post < ApplicationRecord
  MAX_BODY_LENGTH = 280
  HASHTAG_REGEX   = /(?<![\w#])#([A-Za-z0-9_]+)/.freeze   # word chars after a # not preceded by another word char

  belongs_to :user

  has_many :comments, dependent: :destroy
  has_many :likes,    as: :likeable, dependent: :destroy   # polymorphic — see Like

  has_many :post_hashtags, dependent: :destroy
  has_many :hashtags, through: :post_hashtags

  normalizes :body, with: ->(b) { b.to_s.strip }

  validates :body, presence: true, length: { maximum: MAX_BODY_LENGTH }

  scope :recent,      -> { order(created_at: :desc) }
  scope :from_users,  ->(user_ids) { where(user_id: user_ids) }
  scope :with_author, -> { includes(:user) }

  # Run after the row is committed (not just saved) so other readers always see
  # the post if they see its hashtags. Idempotent — re-running won't duplicate
  # because of the unique (post_id, hashtag_id) index + find_or_create_by.
  after_create_commit :parse_hashtags

  private

  def parse_hashtags
    names = body.to_s.scan(HASHTAG_REGEX).flatten.map(&:downcase).uniq
    names.each do |name|
      tag = Hashtag.find_or_create_by!(name: name)
      post_hashtags.find_or_create_by!(hashtag: tag)
    end
  end
end

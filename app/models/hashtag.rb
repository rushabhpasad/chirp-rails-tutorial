class Hashtag < ApplicationRecord
  has_many :post_hashtags, dependent: :destroy
  has_many :posts, through: :post_hashtags

  normalizes :name, with: ->(n) { n.to_s.downcase.delete_prefix("#").strip }

  validates :name, presence: true, uniqueness: true

  # Lookup helper used by HashtagsController#show.
  def self.lookup(raw_name)
    find_by(name: raw_name.to_s.downcase.delete_prefix("#"))
  end
end

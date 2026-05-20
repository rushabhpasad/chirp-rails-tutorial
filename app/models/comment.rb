class Comment < ApplicationRecord
  MAX_BODY_LENGTH = 280

  belongs_to :user
  belongs_to :post

  has_many :likes, as: :likeable, dependent: :destroy   # polymorphic — see Like

  normalizes :body, with: ->(b) { b.to_s.strip }

  validates :body, presence: true, length: { maximum: MAX_BODY_LENGTH }

  scope :recent, -> { order(created_at: :asc) }         # comments read top-down (chronological)
end

class Post < ApplicationRecord
  MAX_BODY_LENGTH = 280

  belongs_to :user

  has_many :comments, dependent: :destroy
  has_many :likes,    as: :likeable, dependent: :destroy   # polymorphic — see Like

  normalizes :body, with: ->(b) { b.to_s.strip }

  validates :body, presence: true, length: { maximum: MAX_BODY_LENGTH }

  scope :recent,      -> { order(created_at: :desc) }
  scope :from_users,  ->(user_ids) { where(user_id: user_ids) }
  scope :with_author, -> { includes(:user) }
end

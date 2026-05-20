class Like < ApplicationRecord
  belongs_to :user
  belongs_to :likeable, polymorphic: true   # likeable_type is the class name as a string ("Post", "Comment")

  validates :user_id, uniqueness: { scope: [:likeable_type, :likeable_id] }
end

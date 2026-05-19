class User < ApplicationRecord
  USERNAME_FORMAT = /\A[a-z0-9_]{3,20}\z/i.freeze

  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :posts,    dependent: :destroy

  normalizes :email_address, with: ->(e) { e.strip.downcase }
  normalizes :username,      with: ->(u) { u.to_s.strip.downcase }
  normalizes :bio,           with: ->(b) { b.to_s.strip.presence }

  validates :email_address, presence: true, uniqueness: true
  validates :username,
            presence: true,
            uniqueness: true,
            format: { with: USERNAME_FORMAT, message: "must be 3–20 letters, digits, or underscores" }
  validates :bio, length: { maximum: 280 }, allow_nil: true
end

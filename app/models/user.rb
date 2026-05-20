class User < ApplicationRecord
  USERNAME_FORMAT = /\A[a-z0-9_]{3,20}\z/i.freeze

  AVATAR_CONTENT_TYPES = %w[ image/png image/jpeg image/gif image/webp ].freeze
  AVATAR_MAX_SIZE      = 5.megabytes

  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :posts,    dependent: :destroy
  has_many :comments, dependent: :destroy
  has_many :likes,    dependent: :destroy

  has_one_attached :avatar do |attachable|
    attachable.variant :thumb,  resize_to_fill: [64,  64]
    attachable.variant :medium, resize_to_fill: [160, 160]
  end

  validate :avatar_must_be_a_supported_image

  # --- Follow graph (self-referential through `follows`) ---

  # Rows where I'm the follower (people I follow).
  has_many :active_follows,
           class_name: "Follow",
           foreign_key: :follower_id,
           dependent: :destroy

  # Rows where I'm the followed (people who follow me).
  has_many :passive_follows,
           class_name: "Follow",
           foreign_key: :followed_id,
           dependent: :destroy

  has_many :following, through: :active_follows,  source: :followed
  has_many :followers, through: :passive_follows, source: :follower

  # --- Normalizers + validations ---

  normalizes :email_address, with: ->(e) { e.strip.downcase }
  normalizes :username,      with: ->(u) { u.to_s.strip.downcase }
  normalizes :bio,           with: ->(b) { b.to_s.strip.presence }

  validates :email_address, presence: true, uniqueness: true
  validates :username,
            presence: true,
            uniqueness: true,
            format: { with: USERNAME_FORMAT, message: "must be 3–20 letters, digits, or underscores" }
  validates :bio, length: { maximum: 280 }, allow_nil: true

  # --- Follow helpers ---

  def follow(other_user)
    return if other_user == self
    active_follows.find_or_create_by!(followed: other_user)
  end

  def unfollow(other_user)
    active_follows.find_by(followed: other_user)&.destroy
  end

  def following?(other_user)
    following.exists?(other_user.id)
  end

  def liked?(likeable)
    likes.exists?(likeable: likeable)
  end

  # IDs that should appear in this user's timeline: people they follow + themselves.
  def timeline_user_ids
    following.ids + [id]
  end

  private

  def avatar_must_be_a_supported_image
    return unless avatar.attached?

    unless avatar.blob.content_type.in?(AVATAR_CONTENT_TYPES)
      errors.add(:avatar, "must be a PNG, JPEG, GIF, or WebP image")
      avatar.detach   # drop the in-memory attachment so the failed save doesn't dangle
      return
    end

    if avatar.blob.byte_size > AVATAR_MAX_SIZE
      errors.add(:avatar, "must be under #{AVATAR_MAX_SIZE / 1.megabyte} MB")
      avatar.detach
    end
  end
end

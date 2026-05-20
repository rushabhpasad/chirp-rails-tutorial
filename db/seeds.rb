# Idempotent seeds — safe to re-run.
#
# Creates 3 sample users and a handful of posts so the dev timeline isn't empty.
# Sign in to any of them with password "secret123".

USERS = [
  { username: "ada",    email_address: "ada@example.com",    bio: "First programmer. Counting cards." },
  { username: "linus",  email_address: "linus@example.com",  bio: "Just for fun." },
  { username: "grace",  email_address: "grace@example.com",  bio: "Mother of COBOL. Nanoseconds in hand." }
].freeze

POSTS = {
  "ada"   => [
    "Just sketched out the Analytical Engine. Anyone want to review? #computing #history",
    "Ordered more punch cards. They never seem to last. #cards"
  ],
  "linus" => [
    "Pushed v0.01. It boots. #linux",
    "Filesystem: not pretty, but it works. #linux #ext"
  ],
  "grace" => [
    "A nanosecond is a foot of wire. Carry one around as a reminder. #teaching",
    "If you have a good idea, do it. Easier to apologize than ask permission. #wisdom"
  ]
}.freeze

USERS.each do |attrs|
  User.find_or_create_by!(username: attrs[:username]) do |u|
    u.email_address         = attrs[:email_address]
    u.bio                   = attrs[:bio]
    u.password              = "secret123"
    u.password_confirmation = "secret123"
  end
end

POSTS.each do |username, bodies|
  user = User.find_by!(username: username)
  bodies.each do |body|
    user.posts.find_or_create_by!(body: body)
  end
end

# A small follow graph so the timeline isn't a single-user feed.
# ada → linus, linus → grace, grace → ada
FOLLOWS = [
  %w[ ada   linus ],
  %w[ linus grace ],
  %w[ grace ada   ]
].freeze

FOLLOWS.each do |follower_name, followed_name|
  follower = User.find_by!(username: follower_name)
  followed = User.find_by!(username: followed_name)
  follower.follow(followed)
end

# A couple of comments + likes so the dev DB has some interaction data.
ada   = User.find_by!(username: "ada")
linus = User.find_by!(username: "linus")
grace = User.find_by!(username: "grace")

linus_first   = linus.posts.find_by!(body: "Pushed v0.01. It boots. #linux")
ada_first     = ada.posts.find_by!(body: "Just sketched out the Analytical Engine. Anyone want to review? #computing #history")

# Comments (idempotent via find_or_create_by)
ada_comment = linus_first.comments.find_or_create_by!(user: ada, body: "Ship it 🚢")
grace.comments.find_or_create_by!(post: ada_first, body: "Excellent. Submit it for review.")

# Likes (find_or_create_by is naturally idempotent — covers the polymorphic API)
linus.likes.find_or_create_by!(likeable: ada_first)
grace.likes.find_or_create_by!(likeable: ada_first)
ada.likes.find_or_create_by!(likeable: linus_first)
linus.likes.find_or_create_by!(likeable: ada_comment)   # like on a comment, not a post

# Attach a sample avatar to ada so the UI demos the variant pipeline.
# (re-uses the stock Rails icon ships in public/icon.png — pure dev convenience)
unless ada.avatar.attached?
  ada.avatar.attach(
    io:           File.open(Rails.root.join("public/icon.png")),
    filename:     "ada.png",
    content_type: "image/png"
  )
end

puts "Seeded #{User.count} users, #{Post.count} posts, #{Follow.count} follows, " \
     "#{Comment.count} comments, #{Like.count} likes, #{Hashtag.count} hashtags."

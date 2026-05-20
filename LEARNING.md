# LEARNING.md — How to read this codebase

This is a reading guide, not API docs. Follow the sections in order. Each section explains a concept and points to the file (and often the line) where you can see it for real.

The goal: by the time you've read all 8 sections, you'll be able to read any Rails codebase without getting lost.

> **Status:** All eight sections complete (Phases 0–6 done). Section 3 covers self-referential, `has_many :through`, polymorphic, callbacks, and ActiveStorage. Section 5 covers views, partials, layouts, form helpers, helpers, Hotwire (Drive + Frames + Streams), and Propshaft.

---

## 0. Running the app

You don't have a persistent shell PATH set up yet — by choice. Until you add the two lines below to `~/.zshrc`, you'll run Rails commands with this prefix:

```sh
PATH="/opt/homebrew/opt/ruby/bin:/opt/homebrew/lib/ruby/gems/4.0.0/bin:$PATH"
```

…or, easier, just add this to the bottom of `~/.zshrc` once and forget about it:

```sh
# Homebrew Ruby + Rubygems binstubs
export PATH="/opt/homebrew/opt/ruby/bin:$PATH"
export PATH="/opt/homebrew/lib/ruby/gems/4.0.0/bin:$PATH"
```

Then `source ~/.zshrc` (or open a new terminal) and `ruby -v`, `rails -v` will just work.

**To boot the dev server:**

```sh
cd /Users/rpasad/temp/chirp
bin/dev          # runs rails server + tailwind watcher together via foreman
# or:
bin/rails server # just rails, no tailwind rebuild
```

Then open <http://localhost:3000>.

**Stopping it:** `Ctrl-C` in the terminal where it's running.

**Common entry-point commands you'll use a lot:**

| Command | What it does |
| --- | --- |
| `bin/rails console` | A Ruby REPL with your app's models loaded. Try `User.count` (later). |
| `bin/rails routes` | Print every URL the app responds to and which controller handles it. |
| `bin/rails db:migrate` | Apply pending database migrations. |
| `bin/rails db:rollback` | Undo the last migration. |
| `bin/rails test` | Run the test suite. |
| `bin/rails generate <thing>` | Code generators — see Section 6. |

---

## 1. Ruby in 20 minutes

Just enough syntax to read Rails. Don't try to memorize this — refer back to it when you see something unfamiliar.

### 1.1 Everything is an object

```ruby
"hello".upcase       # => "HELLO"
42.even?             # => true
nil.to_s             # => ""
[1, 2, 3].map { |n| n * 2 }   # => [2, 4, 6]
```

Even `nil`, `true`, `false`, integers, and strings are objects. You call methods on them.

### 1.2 Symbols vs. strings

```ruby
"hello"   # a String. Mutable, allocated each time.
:hello    # a Symbol. Immutable, deduplicated. Cheap to compare.
```

Rails uses symbols heavily for keys (`:user_id`, `:presence`, `:through`). Rule of thumb: **labels and identifiers → symbols; user-facing text → strings.**

### 1.3 Hashes — and Ruby's shorthand

```ruby
# old style
user = { :name => "Ada", :age => 36 }

# modern style — when the key is a symbol, write it like JSON
user = { name: "Ada", age: 36 }

user[:name]   # => "Ada"
```

When a method takes a hash as its last argument, you can drop the `{}`:

```ruby
def greet(person)
  "Hi, #{person[:name]}"
end

greet(name: "Ada", age: 36)   # the {} is implied
```

This is everywhere in Rails. `validates :body, presence: true, length: { maximum: 280 }` is one method call with one hash argument.

### 1.4 Blocks — Ruby's killer feature

A block is an anonymous chunk of code passed to a method. Two syntaxes:

```ruby
# do…end for multi-line
[1, 2, 3].each do |n|
  puts n * 2
end

# {} for single-line
[1, 2, 3].each { |n| puts n * 2 }
```

`|n|` is the parameter the block receives. Rails uses blocks for routing (`do…end`), iteration, transactions, callbacks — everywhere.

### 1.5 Classes, instances, and `attr_accessor`

```ruby
class Cat
  attr_accessor :name, :age          # auto-defines getters and setters

  def initialize(name, age)          # called by Cat.new(...)
    @name = name                     # @ = instance variable
    @age  = age
  end

  def greet
    "meow, I'm #{@name}"
  end
end

milo = Cat.new("Milo", 3)
milo.name        # => "Milo"   (getter from attr_accessor)
milo.name = "Mr. Milo"          # (setter from attr_accessor)
milo.greet       # => "meow, I'm Mr. Milo"
```

- `@name` is an **instance variable** (lives on this Cat).
- No `@` = local variable (lives in this method only).
- `attr_accessor :name` = "auto-generate `name` and `name=` methods that read/write `@name`."
- There's also `attr_reader` (getter only) and `attr_writer` (setter only).

### 1.6 Modules — Ruby's mixins

```ruby
module Greetable
  def greet
    "hello from #{self.class.name}"
  end
end

class Dog
  include Greetable
end

Dog.new.greet   # => "hello from Dog"
```

Modules are bags of methods you can mix into multiple classes. Rails uses them constantly — `ActiveModel::Validations`, `ActiveSupport::Concern`, the auth `Authentication` concern we'll add in Phase 1.

### 1.7 `self`, `def self.something`, and class methods

```ruby
class Cat
  def self.species              # class method (called on Cat)
    "Felis catus"
  end

  def name                       # instance method (called on a cat)
    @name
  end
end

Cat.species         # => "Felis catus"
Cat.new.name        # => nil
```

In ActiveRecord, `User.find(1)` is a class method; `user.email` is an instance method.

### 1.8 `nil`, `&.`, and truthiness

- Only `nil` and `false` are falsy. **Everything else is truthy** — including `0` and `""`.
- `user&.name` is "safe navigation": if `user` is nil, returns nil instead of crashing. (Like `user?.name` in TS.)
- `user&.posts&.first&.body` — chains safely.

### 1.9 Implicit return

Ruby methods return the value of their **last expression**. No `return` needed.

```ruby
def add(a, b)
  a + b           # this is what gets returned
end

add(2, 3)         # => 5
```

`return` exists for early exits, but most idiomatic Ruby relies on implicit return.

### 1.10 String interpolation

```ruby
name = "Ada"
"Hello, #{name}!"     # => "Hello, Ada!"
```

Only works inside **double-quoted** strings, not single-quoted.

---

That's the 20-minute tour. If you can read those examples without confusion, you can read Rails. Move on.

---

## 2. The MVC tour — trace a request end-to-end

Rails follows the **Model–View–Controller** pattern. When a request comes in, it flows: **router → controller → (model) → view → response**. Let's trace it.

### 2.1 The router (`config/routes.rb`)

`config/routes.rb:1-14` — this is the URL table. Right now it has only one line that does something:

```ruby
get "up" => "rails/health#show", as: :rails_health_check
```

Read this as: *"a GET request to /up is handled by `Rails::HealthController#show`, and we can refer to this route in code as `rails_health_check_path`."*

The commented-out `root "posts#index"` line is where we'll point `/` at our timeline in Phase 2. Once we do, the router will say: *"GET / → `PostsController#index`."*

**Print all routes anytime:**
```sh
bin/rails routes
```

### 2.2 The controller (`app/controllers/`)

`app/controllers/application_controller.rb:1-7` — the base class every controller in your app inherits from. Look at it now:

```ruby
class ApplicationController < ActionController::Base
  allow_browser versions: :modern
  stale_when_importmap_changes
end
```

- `< ActionController::Base` — inheritance. ApplicationController gets all the controller machinery for free.
- `allow_browser versions: :modern` — class-level method call. Adds a `before_action` that 426-rejects very old browsers.

Your future `PostsController`, `UsersController`, etc. will all inherit from this, so anything you put here applies app-wide.

A controller action is just a method. When `GET /posts` hits, Rails calls `PostsController#index`. The method's job: load whatever data the view needs, then render (or redirect). It does NOT contain business logic — that goes in models.

### 2.3 The model (`app/models/`)

Empty for now (other than `app/models/application_record.rb`, which all your models will inherit from). Models are where your domain lives: data shape, validations, associations, business rules.

A model class corresponds to a table. `class Post < ApplicationRecord` automatically maps to the `posts` table. We'll add real models in Phase 2.

### 2.4 The view (`app/views/`)

ERB templates — HTML with embedded Ruby. Two tag styles:

```erb
<%  ruby code that runs but renders nothing  %>
<%= ruby code whose return value gets rendered %>
```

Open `app/views/layouts/application.html.erb` and you'll see the page wrapper that every page reuses. Specifically:

- `app/views/layouts/application.html.erb:4` — `<%= content_for(:title) || "Chirp" %>` lets each page override the title.
- `app/views/layouts/application.html.erb:22` — `<%= stylesheet_link_tag :app, "data-turbo-track": "reload" %>` pulls in compiled CSS.
- `app/views/layouts/application.html.erb:23` — `<%= javascript_importmap_tags %>` — wires up importmap-managed JS.
- `app/views/layouts/application.html.erb:28` — `<%= yield %>` — this is where each individual page's view gets injected.

Per-page view files live in `app/views/<controller_name>/<action_name>.html.erb`. So `PostsController#index` (when we build it) will render `app/views/posts/index.html.erb`.

### 2.5 Putting it together — what happens when you visit /

Right now there's no route for `/`, so you get Rails' built-in welcome page (a one-off rendered by `Rails::WelcomeController#index`, which is why `bin/rails server` logs show `Processing by Rails::WelcomeController#index`).

In Phase 2, after we uncomment `root "posts#index"` and write `PostsController#index`, the flow becomes:

```
GET /
  → routes.rb says "posts#index"
  → PostsController#index runs
      → @posts = Post.recent.includes(:user)        (Active Record query)
  → renders app/views/posts/index.html.erb
      → that template loops over @posts and renders the _post partial
  → wrapped in app/views/layouts/application.html.erb
  → HTML response goes back to browser
```

You'll trace exactly this in Phase 2. For now, just internalize the **router → controller → model → view → response** flow.

---

## 3. Models & ActiveRecord

A model is a Ruby class that represents one row in a database table. The class **inherits** from `ApplicationRecord`, which inherits from `ActiveRecord::Base` — that's where all the magic (queries, validations, callbacks, associations) lives.

`app/models/application_record.rb` is the project-level base class. Anything you add there is inherited by every model.

### 3.1 Naming conventions (do not fight these)

| You write | Rails assumes |
| --- | --- |
| `class Post < ApplicationRecord` | Table is `posts` (lowercase, plural) |
| Table has `id` column | Primary key (auto-incrementing integer) |
| Table has `created_at`, `updated_at` | Maintained automatically on save |
| `belongs_to :user` on Post | Foreign key is `user_id` |
| `has_many :posts` on User | Reverse lookup uses `posts.user_id = users.id` |

If you can live with the conventions, your code is one-liners. If you can't (rare), there's a `self.table_name = …` / `foreign_key: :author_id` escape hatch.

### 3.2 Associations

Open `app/models/post.rb` and `app/models/user.rb`. We've used three so far:

```ruby
# app/models/post.rb
belongs_to :user                    # this row points UP at one user

# app/models/user.rb
has_many :sessions, dependent: :destroy
has_many :posts,    dependent: :destroy
```

`dependent: :destroy` means "when a user is deleted, delete their sessions and posts too." Without it, you'd get orphaned rows or a foreign-key violation. The Post model test at `test/models/post_test.rb:43-50` verifies this.

What you get from these associations:

```ruby
user.posts            # AR::Relation — chainable, not yet executed
user.posts.create!(body: "Hi")     # creates with user_id pre-set
user.posts.count                   # SELECT COUNT(*)
post.user                          # loads the parent user
```

Phase 3 introduces two more association shapes worth a closer look:

#### Self-referential `belongs_to` — the Follow model

`app/models/follow.rb:1-15` — both `belongs_to` declarations on `Follow` point at `User`. Because the association names (`:follower`, `:followed`) don't match a `Follower` / `Followed` class, you have to spell it out:

```ruby
belongs_to :follower, class_name: "User"
belongs_to :followed, class_name: "User"
```

Two columns on the same row, both pointing at the *same* table — that's what makes it "self-referential."

The migration uses `t.references :follower, foreign_key: { to_table: :users }` (see `db/migrate/20260519152724_create_follows.rb`). Without `to_table: :users`, Rails would assume there's a `followers` table and the FK would fail.

#### `has_many :through` — the friendly accessors

Once `Follow` exists, the *user* side gets two associations of each kind:

```ruby
# app/models/user.rb
has_many :active_follows,  class_name: "Follow", foreign_key: :follower_id, dependent: :destroy
has_many :passive_follows, class_name: "Follow", foreign_key: :followed_id, dependent: :destroy

has_many :following, through: :active_follows,  source: :followed
has_many :followers, through: :passive_follows, source: :follower
```

The first pair (`active_follows`, `passive_follows`) hands you the join rows directly. The second pair (`following`, `followers`) reaches *through* those join rows to the users on the other side. `source: :followed` says "on the join model, follow the `followed` association to get the actual user."

This gives you a clean API in every layer:

```ruby
alice.following            # => [users alice follows]
alice.followers            # => [users following alice]
alice.following?(bob)      # => true
alice.follow(carol)        # creates a Follow row idempotently
alice.unfollow(bob)        # destroys it
```

Note `Current.user.posts.find(params[:id])` (in `PostsController#destroy`) and the same pattern in `User#follow` — using an association to scope a query is a load-bearing security idiom: a user can't destroy someone else's post or modify their own follow set in a way that affects another user, because the lookup is constrained by the association.

#### Polymorphic `belongs_to` — the Like model

A "like" should attach to either a `Post` or a `Comment`. We don't want two tables (`post_likes`, `comment_likes`) and two near-identical models. Polymorphic associations solve this with one table whose rows can point at *any* model.

`app/models/like.rb:1-6`:

```ruby
class Like < ApplicationRecord
  belongs_to :user
  belongs_to :likeable, polymorphic: true
  validates :user_id, uniqueness: { scope: [:likeable_type, :likeable_id] }
end
```

Two things to notice:

1. **`polymorphic: true`** makes Rails store *two* columns instead of one foreign-key column: `likeable_type` (the model name as a string — `"Post"` or `"Comment"`) and `likeable_id`. The migration line that creates them is `t.references :likeable, polymorphic: true` (`db/migrate/20260520051424_create_likes.rb:6`).
2. **No DB-level foreign key.** Because the target table varies per row, you can't enforce referential integrity at the DB level the way you can for a normal `belongs_to`. The application is responsible for not creating dangling pointers.

The other side — `has_many … as:` — appears on `Post` and `Comment`:

```ruby
# app/models/post.rb
has_many :likes, as: :likeable, dependent: :destroy

# app/models/comment.rb
has_many :likes, as: :likeable, dependent: :destroy
```

`as: :likeable` says "I'm the target side of the polymorphic association named `:likeable`." Rails translates `post.likes` into `Like.where(likeable_type: "Post", likeable_id: post.id)`.

**Uniqueness across the pair.** The validation `uniqueness: { scope: [:likeable_type, :likeable_id] }` is *not* enough on its own — under a race, two concurrent requests can both pass validation and both write a row. We also added a composite unique index in the migration (`add_index :likes, [:user_id, :likeable_type, :likeable_id], unique: true`). That's the only thing that actually prevents the race. Always pair model-level uniqueness with a DB-level unique index.

**Polymorphic in fixtures.** See `test/fixtures/likes.yml` — when the column is polymorphic you write the value as `<row_name> (<ClassName>)`, e.g. `likeable: alices_hello (Post)`. Rails sets both `_id` and `_type` from that one line.

**When to reach for polymorphic.** When you'd otherwise create two near-identical tables/models that differ only in what they belong to. Likes, comments-on-many-things, attachments, tags-on-many-things, audit logs. When the related thing varies but the behavior is the same.

**When *not* to.** When each "type" has materially different behavior or columns. Then you really do want two models, and you're hiding the difference rather than removing it.

#### Callbacks — the Post hashtag parser

Active Record fires callbacks around the save lifecycle: `before_validation`, `after_validation`, `before_save`, `before_create`, `after_create`, `after_save`, `after_commit`, `after_create_commit`, and a handful more. They let you hang behavior off model events without sprinkling it through every caller.

`app/models/post.rb:24-31` uses the callback that's almost always the right default when you trigger side effects:

```ruby
after_create_commit :parse_hashtags

private

def parse_hashtags
  names = body.to_s.scan(HASHTAG_REGEX).flatten.map(&:downcase).uniq
  names.each do |name|
    tag = Hashtag.find_or_create_by!(name: name)
    post_hashtags.find_or_create_by!(hashtag: tag)
  end
end
```

**Why `after_create_commit` and not `after_create`?** `after_create` runs *inside* the surrounding DB transaction. If the transaction later rolls back (because of, say, a downstream validation in a parent), the row goes away but your callback already ran — and any rows it created in *other* tables are now orphans. `after_commit` (and its convenience cousin `after_create_commit`) runs after the transaction commits. The post is real before the callback sees it.

**Idempotency matters.** Callbacks can re-fire (e.g., during re-saves, or if you `Post.find(id).touch`). `find_or_create_by!` + the unique compound index on `(post_id, hashtag_id)` makes the parser safe to run twice without duplicate rows.

**When NOT to reach for a callback.** When the side effect belongs to the caller, not the model — e.g., "send a welcome email" usually belongs in the sign-up controller (or a service object the controller calls), not in `User#after_create`. Callbacks are easy to add and hard to remove; a long chain of them turns a model into a hard-to-reason-about machine. Use them for invariants the model itself owns (cache columns, derived data, hashtag extraction); reach for service objects or jobs for everything else.

#### ActiveStorage — file attachments without a separate table

Avatar uploads use Rails' built-in ActiveStorage. The setup is three calls:

1. `bin/rails active_storage:install` creates three tables: `active_storage_blobs` (the actual file metadata + checksum), `active_storage_attachments` (the join row tying a blob to a model), and `active_storage_variant_records` (cached image variants).
2. `app/models/user.rb` declares `has_one_attached :avatar do |attachable| … end`. Inside the block, you predefine *named variants* — image transformations Rails will produce lazily on first request and cache.
3. The settings form just has `<%= form.file_field :avatar %>` — Rails auto-sets `multipart: true` on the surrounding `form_with`.

Rendering uses `image_tag(user.avatar.variant(:thumb))`. The first time someone hits that URL, ActiveStorage generates the resized image (via image_processing + libvips) and caches it. Subsequent requests serve from cache. The URL itself is signed and time-limited so attackers can't hit `?w=99999` to DoS your server.

**Content-type & size validation.** ActiveStorage doesn't validate uploads by default — you do. See `app/models/user.rb:78-90` for `avatar_must_be_a_supported_image`, which checks `avatar.blob.content_type` and `byte_size`, and `.detach`es the attachment on rejection so the failed save doesn't leave a dangling blob. Trust the bytes, not the form-supplied content type: ActiveStorage re-analyzes the file, so passing `Content-Type: text/plain` while sending real PNG bytes will still be detected as `image/png`. Your test must use an actual non-image file — see `test/fixtures/files/not_an_image.txt` for that case.

**Storage backend.** In `config/storage.yml`, dev uses local disk (`storage/`); production typically swaps in S3, GCS, or Azure with one line. No code changes needed in your models. That's the value of ActiveStorage — the file lifecycle is the same regardless of where bytes live.

### 3.3 Validations

Validations live on the model, not the controller — they're the contract for "is this row allowed to be saved." See `app/models/post.rb:8`:

```ruby
validates :body, presence: true, length: { maximum: MAX_BODY_LENGTH }
```

Lots of built-in validators: `presence`, `length`, `numericality`, `format`, `uniqueness`, `inclusion`, `confirmation`. You can also write custom ones:

```ruby
validate :no_self_follow

private
def no_self_follow
  errors.add(:followed_id, "can't follow yourself") if follower_id == followed_id
end
```

`save` returns true/false based on validation. `save!` raises. `valid?` runs validations without saving (useful in tests; you'll see this in `test/models/post_test.rb`).

### 3.4 Scopes — named queries

A scope is a class-level method that returns a chainable `ActiveRecord::Relation`. See `app/models/post.rb:10-12`:

```ruby
scope :recent,      -> { order(created_at: :desc) }
scope :from_users,  ->(user_ids) { where(user_id: user_ids) }
scope :with_author, -> { includes(:user) }
```

Then in the controller (`app/controllers/posts_controller.rb:6`):

```ruby
@posts = Post.recent.with_author.limit(50)
```

Scopes can be chained because each returns a relation. The SQL doesn't run until you iterate (`.each`, `.to_a`) or take a finalizer (`.count`, `.first`, `.pluck`).

You could write `recent` as a plain class method — `def self.recent; order(...); end`. Scopes are syntactic sugar; the convention is "use `scope` when it's a simple lambda returning a relation."

### 3.5 The `normalizes` API

Rails 8 added `normalizes`, used in both our models. It runs a lambda on the attribute before validation/save:

```ruby
# app/models/user.rb:6
normalizes :email_address, with: ->(e) { e.strip.downcase }

# app/models/post.rb:6
normalizes :body, with: ->(b) { b.to_s.strip }
```

This means `User.new(email_address: " ADA@example.com ").email_address == "ada@example.com"` — no manual `.strip.downcase` on every read. It's the right place for input cleanup that the model owns.

### 3.6 The query interface (the part you'll use daily)

| Code | SQL it generates |
| --- | --- |
| `Post.all` | `SELECT * FROM posts` |
| `Post.find(1)` | `WHERE id = 1` — raises if missing |
| `Post.find_by(body: "hi")` | `WHERE body = 'hi' LIMIT 1` — returns `nil` if missing |
| `Post.find_by!(...)` | Same, but raises `RecordNotFound` |
| `Post.where(user: alice)` | `WHERE user_id = ?` |
| `Post.where("created_at > ?", 1.day.ago)` | parameterized |
| `Post.order(created_at: :desc)` | `ORDER BY` |
| `Post.limit(10).offset(20)` | `LIMIT 10 OFFSET 20` |
| `Post.pluck(:body)` | `SELECT body` — returns plain array, not model objects |
| `Post.count` | `SELECT COUNT(*)` |
| `Post.exists?` | `SELECT 1 … LIMIT 1` |
| `Post.includes(:user)` | Eager-loads users (avoids N+1) |

**The N+1 trap.** If you render a list of posts and each `_post` partial reads `post.user.username`, Rails will issue one SELECT per post unless you `.includes(:user)` upfront. We do this via `with_author` (a scope wrapping `includes`). The Rails server log will show "(1 query, 1 cached)" instead of "(50 queries)" — keep an eye on it.

### 3.7 Creating, updating, deleting

```ruby
post = Post.new(body: "Hi")        # not saved yet
post.save                          # returns true/false
post.save!                         # raises on validation failure

Post.create(user: alice, body: "Hi")     # new + save
Post.create!(user: alice, body: "Hi")    # new + save! (raises on failure)

post.update(body: "Edited")        # assign + save
post.update!(body: "Edited")       # raises on failure

post.destroy                       # delete + fire callbacks
post.delete                        # raw DELETE — skips callbacks; use sparingly
```

### 3.8 Try it in the console

Open a Rails console (`bin/rails console`) and play:

```ruby
User.count                                   # SELECT COUNT(*) FROM users
User.find_by(username: "ada")                # one user (or nil)
ada = User.find_by!(username: "ada")
ada.posts.count
ada.posts.recent.first.body
Post.recent.with_author.limit(3).map { |p| "#{p.user.username}: #{p.body}" }
```

The console is the fastest way to internalize the query API. See Section 8.

---

---

## 4. Controllers, sessions, strong params

Controllers are the layer between routes and models/views. Each public method on a controller is an **action** — the router maps a URL to an action.

### 4.1 The base class & inheritance

Every controller in the app extends `ApplicationController`, which itself extends `ActionController::Base`. That gives you method lookup like this:

```
UsersController (your code)
   └─ < ApplicationController (also yours)
         └─ < ActionController::Base (Rails)
```

`app/controllers/application_controller.rb:1-8` — anything declared here is inherited by every controller. Our base class includes the `Authentication` concern (line 2), which forces every action to require authentication unless explicitly opted out.

### 4.2 Concerns — modules with class-level helpers

`app/controllers/concerns/authentication.rb:1-52` is a textbook example of an `ActiveSupport::Concern`. Three things to notice:

- `extend ActiveSupport::Concern` (line 2) — lets the module define `included do` and `class_methods do` blocks.
- `included do` (line 4) — code that runs in the *class* that includes the concern. Here it adds a `before_action :require_authentication` filter app-wide.
- `class_methods do` (line 9) — methods that become *class methods* on the includer. That's why `UsersController.allow_unauthenticated_access` works.

`app/controllers/users_controller.rb:2` uses that class method to opt out:

```ruby
allow_unauthenticated_access only: %i[ new create show ]
```

Translation: "for the `new`, `create`, and `show` actions, skip the require-authentication filter." Everything else (`edit`, `update`) still requires a logged-in user.

### 4.3 `before_action` filters

`before_action` registers a method to run before each action (optionally filtered by `:only` / `:except`). Two examples:

- `app/controllers/users_controller.rb:3` — `before_action :set_user_from_username, only: :show` — loads `@user` before the `show` action runs.
- The generated `Authentication#require_authentication` runs before every action unless skipped.

If a `before_action` calls `redirect_to` or `render`, the action itself is skipped — that's how auth-required redirects work. See `app/controllers/concerns/authentication.rb:32-35` for `request_authentication` which redirects to `new_session_path`.

### 4.4 Strong parameters

Rails refuses to let you mass-assign attributes from untrusted user input. You must explicitly whitelist them via `params.require(:user).permit(:username, :bio, …)`. The contract is:

- `params.require(:user)` — the request *must* have a `user` key, or 400 with `ParameterMissing`.
- `.permit(:username, :bio)` — only these two keys survive; anything else (like `:admin = true`) gets stripped.

See `app/controllers/users_controller.rb:42-48` for both flavors:

```ruby
def sign_up_params
  params.require(:user).permit(:email_address, :username, :password, :password_confirmation, :bio)
end

def settings_params
  params.require(:user).permit(:username, :bio)
end
```

`settings_params` deliberately omits `:email_address` and `:password` — settings shouldn't change those. The whitelist is a security boundary.

### 4.5 The session model

Rails 8's built-in auth doesn't use the in-memory `session` cookie hash for user identity — it uses a database-backed `Session` record (`app/models/session.rb`) with the session's ID stored in a signed cookie. Trace it:

1. `start_new_session_for(user)` (`app/controllers/concerns/authentication.rb:41-46`) creates a `Session` row and writes its ID into `cookies.signed.permanent[:session_id]`.
2. On every subsequent request, `resume_session` (line 24) reads that cookie and loads the matching `Session`.
3. `Current.session ||= …` stores it in `Current` — an `ActiveSupport::CurrentAttributes` thread-local. `Current.user` then delegates to `session.user` (see `app/models/current.rb:3`).

Why DB-backed? You can revoke a session by deleting the row. Signing out (`terminate_session`, line 48) destroys the row + deletes the cookie.

### 4.6 `redirect_to` vs. `render`

Two outcomes for any action:

| Verb | What it does | When to use |
| --- | --- | --- |
| `redirect_to path` | Sends a 302/303; browser does a fresh GET | After a successful POST/PATCH/DELETE (Post-Redirect-Get pattern) |
| `render :view` | Renders a template inline | When you want to re-show a form with errors |

`app/controllers/users_controller.rb:11-17` is the canonical pattern:

```ruby
if @user.save
  start_new_session_for @user
  redirect_to root_path, notice: "Welcome to Chirp, @#{@user.username}!"
else
  render :new, status: :unprocessable_entity
end
```

The `status: :unprocessable_entity` (422) on the failure path is important for Hotwire / Turbo — it tells Turbo to re-render the form with the validation errors instead of treating the response as a successful navigation.

### 4.7 Flash

`redirect_to` accepts `notice:` / `alert:` shortcuts. The values are stored in a special `flash` hash that survives exactly one redirect, then evaporates. Our layout renders the flash via `app/views/shared/_flash.html.erb`, then it's gone on the next page load.

### 4.8 Rate limiting

`app/controllers/sessions_controller.rb:3` shows a Rails 8 nicety:

```ruby
rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_session_path, alert: "Try again later." }
```

10 sign-in attempts per IP per 3 minutes, then redirect with an error. Uses the `Rails.cache` backend (Solid Cache in our app). Zero config beyond this one line.

---

---

## 5. Views, partials, layouts, Hotwire

The view layer is what the user actually sees. It's also where Rails has the most conventions you have to internalize — partials, layouts, helpers, route helpers, form builders, Hotwire. Walk through it once and the rest will feel like patterns rather than magic.

### 5.1 ERB recap

Two tag forms, used everywhere:

```erb
<%   ruby code that runs but renders nothing  %>
<%=  ruby code whose return value is rendered %>
<%#  comment — but: do NOT embed <%= … %> inside; ERB still parses the inner tags %>
```

Output is HTML-escaped by default. `string.html_safe` marks a string as already-safe so Rails won't escape it again. `safe_join(array)` is the right way to concatenate a mix of safe and unsafe strings — see `app/helpers/application_helper.rb:25` (`linkify_hashtags`).

### 5.2 Layouts and `yield`

Every controller action renders a template wrapped in a layout. The default layout is `app/views/layouts/application.html.erb` — open it and trace:

- `<%= content_for(:title) || "Chirp" %>` (line 4) — each page sets its own title via `<% content_for :title, "Settings · Chirp" %>` at the top of the page template.
- `<%= csrf_meta_tags %>` (line 9) — emits the CSRF token; required for form posts.
- `<%= stylesheet_link_tag :app %>` (line 22) — pulls the compiled Tailwind CSS.
- `<%= javascript_importmap_tags %>` (line 23) — wires up importmap-managed JS (Turbo + Stimulus).
- `<%= yield %>` (line 53) — this is where the per-action template gets injected.

You override layouts per controller (`layout "minimal"`) or per action (`render layout: "minimal"`) if you ever need to. We don't, here.

### 5.3 Partials and the underscore convention

A partial is a view fragment whose filename starts with `_`. Reference it without the underscore in `render`:

| File | How you render it |
| --- | --- |
| `app/views/posts/_post.html.erb` | `render "post", post: foo` or `render foo` (if foo is a Post) |
| `app/views/shared/_flash.html.erb` | `render "shared/flash"` |
| `app/views/likes/_button.html.erb` | `render "likes/button", likeable: foo` |

**Lookup rules.** `render "post"` looks for `<current_controller>/_post.html.erb` first, then falls back to `application/_post.html.erb`. So a partial rendered from a view *can* fail to find itself if a different controller is doing the rendering — see `app/views/posts/show.html.erb:8` (`render "posts/post", post: @post`), which uses the absolute path. That's the safe choice for any partial you might render from a controller other than its own.

### 5.4 Collection rendering

`<%= render @posts %>` is the single most idiomatic line in a Rails view. For a collection, Rails:

1. Looks at the class of the first element (`Post`).
2. Finds `app/views/posts/_post.html.erb`.
3. Renders it once per element, with the local `post` (the singular class name) set to each element in turn.

You can override the locals' name: `render partial: "blurb", collection: @posts, as: :p` would expose each post as `p`. But the convention covers 95% of cases — name your partial after the class, and `render @collection` just works.

### 5.5 Form helpers

`form_with model: @post` is the magic builder. It infers:

- The HTTP method (POST for new records, PATCH for existing).
- The URL (`/posts` or `/posts/:id`).
- The form field name prefix (`post[body]`, `post[user_id]`, …) — which is what `params.require(:post).permit(...)` in the controller then pulls out.
- Whether the form needs `multipart: true` (Rails turns this on automatically when you include a `file_field`).

`form.text_field :body`, `form.text_area :body`, `form.email_field :email_address`, `form.file_field :avatar`, `form.submit "Save"` — these build inputs with the right name attribute. They also pre-populate from `@post` if it has the attribute set, which is what makes "re-render the form with what the user typed + errors" trivial.

`button_to` is "a one-button form." It generates a real `<form>` with a hidden CSRF token and a single submit button — used everywhere we need a destructive action (delete a post, sign out, follow/unfollow). It's the right way to do destructive actions; `link_to … method: :delete` is deprecated because it depends on JS to intercept the click.

### 5.6 `link_to`, route helpers, and CSRF

`link_to "@#{post.user.username}", profile_path(username: post.user.username)` — first argument is the visible text, second is the URL (a route helper is just easier to type than a raw string).

Route helpers come from `config/routes.rb`. `resources :posts` gives you `posts_path` (index/create), `post_path(post)` (show/destroy), `new_post_path`, `edit_post_path(post)`. Named routes (`get "/sign_up", as: :sign_up`) give you `sign_up_path`. Run `bin/rails routes` to see them all.

### 5.7 Helpers — your custom view methods

Anything in `app/helpers/*.rb` is auto-mixed into every view. We have two custom helpers in `app/helpers/application_helper.rb`:

- `avatar_tag(user, size:, css:)` — renders the variant image, or an initials placeholder when the user hasn't uploaded one. Hides ActiveStorage and the "what if it's missing" logic from every template.
- `linkify_hashtags(text)` — turns `#word` into `<a href="/tags/word">#word</a>` while leaving the rest of the body HTML-escaped. The key implementation detail: it scans the *raw* text first, then escapes each non-tag chunk, then `safe_join`s the result. If you escape first and then scan, the `&#39;` in `Carol's` looks like a `#39` hashtag — really.

Rule of thumb: extract a helper the moment a view file starts containing more Ruby than HTML.

### 5.8 Hotwire — Turbo Drive, Turbo Frames, Turbo Streams

Hotwire is the default JS layer in Rails 8. Three pieces; we use one and a half.

#### Turbo Drive (always on)

Every `<a>` and `<form>` becomes an async navigation by default. Turbo intercepts the click/submit, fetches the next page via fetch(), and swaps just the `<body>` — no full document reload. Effect: navigation feels SPA-fast without writing a single line of JS. The cost: no JS at all on most pages.

Turbo Drive is opt-in to disable per-element (`data: { turbo: false }`) and per-link (`data: { turbo_method: :delete, turbo_confirm: "Sure?" }` lets you turn a `<a>` into a real DELETE if you must).

#### Turbo Frames (we use this on the like button)

A `<turbo-frame id="X">` element is a self-contained chunk of the page. When a link or form *inside* the frame triggers a navigation:

1. Turbo issues the request to the URL.
2. Server responds (full page, or a partial with the frame).
3. Turbo finds `<turbo-frame id="X">` in the response and swaps **only that frame's content** into the current page — everything outside the frame stays untouched.

Open `app/views/likes/_button.html.erb`. The whole partial is wrapped in:

```erb
<%= turbo_frame_tag "like_for_#{likeable.class.name.downcase}_#{likeable.id}" do %>
  …
<% end %>
```

When you click ♡, the form posts to `/posts/:id/like`. The controller does its work and `redirect_back`s to the page you were on. Turbo follows the redirect, requests the new full page HTML, and finds the same `<turbo-frame id="like_for_post_42">` in it — but with `♥ 1` now instead of `♡ 0`. It swaps that frame's content in and you stay where you were.

**The two requirements:** the frame ID has to be stable (we derive it from `likeable.class` + `likeable.id`), and the destination page has to render a frame with that same ID. Both are satisfied because we always render likes through the same partial.

#### Turbo Streams (we don't use, but worth knowing)

A response of `Content-Type: text/vnd.turbo-stream.html` containing `<turbo-stream action="replace" target="...">` lets the server push targeted DOM mutations after a form submit, without a full-page round-trip. Useful for "broadcast this new post to everyone with the timeline open" via Action Cable. Heavier than frames; reach for it when frames aren't expressive enough.

### 5.9 Stimulus (the modest JS framework)

Hotwire's other half. You write a controller (`app/javascript/controllers/foo_controller.js`), reference it from a `data-controller="foo"` attribute, and Stimulus binds it. We don't have any custom Stimulus controllers — Turbo Drive + Turbo Frames + Tailwind's hover/focus states cover everything. Add one when you need real client-side interactivity (an autocomplete dropdown, a drag-and-drop reorder, a character counter on the post composer).

### 5.10 Propshaft (the asset pipeline)

Rails 8's asset pipeline is **Propshaft** — a simple "fingerprint files and serve them" model. CSS goes through `tailwindcss-rails`, which runs the Tailwind CLI in watch mode (see `Procfile.dev:2`) to compile `app/assets/tailwind/application.css` → `app/assets/builds/application.css`. Propshaft then fingerprints that built file in production.

JS uses **importmap** (`config/importmap.rb`) — no bundler, no `node_modules`. Modern browsers load ES modules natively; the importmap just maps `import "@hotwired/turbo-rails"` → a real URL Propshaft serves.

That's a deliberately small surface area. No Webpack, no Vite, no `npm install` for your stylesheets. If you've used Next.js or modern React tooling, the simplicity is jarring at first — and freeing once you internalize it.

---

---

## 6. Migrations & the schema

A migration is a versioned, reversible change to the database schema. Every change to your database — new column, new table, new index — ships as a migration file. Two reasons for this:

1. **Reproducibility.** Anyone cloning the repo can run `bin/rails db:migrate` and get the exact same schema.
2. **Reversibility.** Migrations declare the change; Rails figures out how to undo it.

### 6.1 The migration file

Open `db/migrate/20260519122241_add_username_and_bio_to_users.rb`. Note three things:

1. **Filename starts with a timestamp.** That's the version. Migrations run in timestamp order, and a "schema version" pointer remembers the last one applied. You won't ever hand-edit this number.
2. **Class name matches the filename.** `AddUsernameAndBioToUsers` ↔ `add_username_and_bio_to_users`. Rails enforces this.
3. **One `change` method.** Inside, you describe the change in a forward-looking way:

   ```ruby
   add_column :users, :username, :string, null: false
   add_column :users, :bio,      :text
   add_index  :users, :username, unique: true
   ```

   Rails knows how to invert each of these — `bin/rails db:rollback` will run `remove_column` / `remove_index`.

For more complex migrations where reversal isn't obvious, you write `def up` and `def down` separately.

### 6.2 Common migration operations

| Operation | Example |
| --- | --- |
| Create a table | `create_table :posts do |t| ; t.text :body ; t.timestamps ; end` |
| Add a column | `add_column :users, :tagline, :string` |
| Add an index | `add_index :users, :username, unique: true` |
| Add a foreign key | `add_reference :posts, :user, null: false, foreign_key: true` |
| Rename | `rename_column :users, :bio, :tagline` |
| Drop | `remove_column :users, :bio` |

`bin/rails generate migration AddTaglineToUsers tagline:string` generates the right file from the convention in the name. Use it when the change is one of the common patterns; write the migration by hand when it isn't.

### 6.3 `db/schema.rb` — the canonical schema

`db/schema.rb` is **generated** from the current state of your test database every time you migrate. **Do not edit it by hand** — it gets overwritten. Look at lines 13-35 of the current `db/schema.rb` to see the current shape of your DB. It's the single source of truth for "what does the schema look like right now."

When a teammate pulls your code:

```sh
bin/rails db:prepare       # creates the DB (if missing) and runs any pending migrations
```

For a clean wipe-and-recreate:

```sh
bin/rails db:reset         # drops, creates, loads schema, runs seeds
```

Test DB sync (Rails handles this automatically most of the time, but you can force it):

```sh
bin/rails db:test:prepare
```

### 6.4 The lifecycle commands

| Command | What it does |
| --- | --- |
| `bin/rails db:migrate` | Apply all pending migrations. Updates `schema.rb`. |
| `bin/rails db:migrate:status` | Show which migrations are pending vs. applied. |
| `bin/rails db:rollback` | Roll back the last migration. Add `STEP=3` to roll back three. |
| `bin/rails db:setup` | Create the DB, load `schema.rb`, run seeds. (For brand-new clones.) |
| `bin/rails db:reset` | Drop, then `db:setup`. (Dangerous in production.) |

---

---

## 7. Tests

Rails ships with **Minitest** as the default test framework. It's simpler than RSpec and reads like prose. We have 26 tests after Phase 1 — go look at them.

### 7.1 Test file conventions

| Directory | Base class | What goes here |
| --- | --- | --- |
| `test/models/` | `ActiveSupport::TestCase` | Validations, scopes, business logic on a model |
| `test/controllers/` | `ActionDispatch::IntegrationTest` | Request → response, including the full middleware stack |
| `test/system/` | `ApplicationSystemTestCase` | Browser-driven end-to-end tests (uses Capybara + Selenium) |
| `test/mailers/` | `ActionMailer::TestCase` | Mailer rendering and delivery |

Convention: `app/models/user.rb` → `test/models/user_test.rb`. Same for controllers, mailers, jobs.

### 7.2 Anatomy of a model test

`test/models/user_test.rb:1-65` — open it. Each test is declared with `test "human-readable name" do … end`. Three assertion patterns you'll see constantly:

```ruby
assert_equal "downcased@example.com", user.email_address    # == comparison
assert_not user.valid?                                       # falsy
assert_includes user.errors.attribute_names, :username       # collection membership
```

Lines 56-64 also show a **private helper** (`build_user`) — when several tests construct an almost-identical object, hoist a helper. Don't paste the same valid attributes everywhere.

### 7.3 Anatomy of an integration test

`test/controllers/users_controller_test.rb:1-72` — these tests boot the full Rails stack: routes, middleware, controller, view rendering. The verbs `get`, `post`, `patch`, `delete` simulate real HTTP requests:

```ruby
get sign_up_path                              # GET /sign_up
post sign_up_path, params: { user: { … } }    # POST /sign_up with form data
assert_response :success                       # 200 status
assert_select "h1", "@alice"                  # h1 contains "@alice"
assert_redirected_to root_path                # 302/303 → /
follow_redirect!                              # follow it
```

Two more idioms worth knowing:

```ruby
# Assert that a block changes the result of some lambda
assert_difference -> { User.count }, +1 do
  post sign_up_path, params: { … }
end

# Assert that a block doesn't change it
assert_no_difference -> { User.count } do
  post sign_up_path, params: { user: { username: "x" } }   # invalid
end
```

### 7.4 Fixtures

`test/fixtures/users.yml` is sample data loaded into the test database before every test. Each top-level key is a fixture name:

```yaml
one:
  email_address: one@example.com
  username: alice
  bio: First user.
  password_digest: <%= password_digest %>
```

Access it in tests via `users(:one)` — that's what `setup { @alice = users(:one) }` in `users_controller_test.rb:4` does. The ERB at the top of `users.yml` lets you compute values (here, a real bcrypt hash so `User#authenticate` actually works).

When you add columns with `null: false`, you must update fixtures or every test will fail with a NOT NULL violation.

### 7.5 Signing in inside tests

`test/test_helpers/session_test_helper.rb:1-19` (auto-generated by the auth generator) gives you `sign_in_as(user)`. It creates a real `Session` row and sets the session cookie. Use it in any integration test that needs an authenticated visitor — `users_controller_test.rb:66` does this for the settings update test.

### 7.6 Running tests

```sh
bin/rails test                                     # everything (except system tests)
bin/rails test test/models/user_test.rb            # one file
bin/rails test test/models/user_test.rb:5          # one test, by line number
bin/rails test:system                              # browser tests (slow; opt-in)
bin/rails test:db                                  # tests that touch the DB
```

The test suite is parallelized by default — `test/test_helper.rb:9` (`parallelize(workers: :number_of_processors)`) spawns one worker process per CPU core, each with its own SQLite DB.

### 7.7 What you should write tests for

| Layer | Test what |
| --- | --- |
| Model | Validations, scopes, callbacks, business methods. Cheap to write, cheap to run, catch most bugs. |
| Controller | Routing wiring (status codes, redirects), auth gates (logged-out gets 302), strong params behavior. |
| System | The handful of end-to-end flows you'd be sad to break: sign-up, post, follow. Slow — don't write 50 of these. |

**Don't test Rails itself.** No need to assert that `has_many :posts` actually loads posts — Rails has those tests. Test *your* behavior on top of Rails.

---

---

## 8. The console, runner, and other tools

These are the tools you'll reach for daily. Spend ten minutes in `bin/rails console` and you'll know more about your app than you'd learn reading code for an hour.

### 8.1 `bin/rails console` — the REPL with your app loaded

```sh
bin/rails console
```

Opens IRB with your full Rails app booted — every model and helper is accessible. Try:

```ruby
User.count
ada = User.find_by!(username: "ada")
ada.posts.recent.limit(3).pluck(:body)

# Build something without saving:
p = Post.new(user: ada, body: "")
p.valid?              # => false
p.errors.full_messages
```

**Sandbox mode** — rolls back every change you make when you `exit`:

```sh
bin/rails console --sandbox
```

Use this when poking at production-shaped data. Open a console with `--sandbox`, mutate happily, exit, and the DB is back where it started.

The console reloads on file changes in dev (Rails uses Spring/Bootsnap caching). If something seems stale, `reload!` re-loads your app code into the running console.

### 8.2 `bin/rails runner` — one-off scripts

When you want to run a Ruby snippet with the app loaded but without an interactive prompt:

```sh
bin/rails runner 'puts User.count'
bin/rails runner script/backfill_usernames.rb
```

Cron jobs / periodic scripts use `runner`. So do one-shot data fixups.

### 8.3 `bin/rails routes` — the URL table

```sh
bin/rails routes              # everything
bin/rails routes -g posts     # filter by name/path containing "posts"
bin/rails routes -E           # expanded view; useful for complex constraints
```

Output columns: prefix (route helper name, append `_path` or `_url`), HTTP verb, URL pattern, controller#action. `posts` in the prefix column means there's a `posts_path` helper you can use in views and controllers.

When a route helper feels missing or wrong, `bin/rails routes -g <thing>` is faster than reading `config/routes.rb`.

### 8.4 `bin/rails db:*` — database tasks

We covered these in Section 6, but the most-used ones:

```sh
bin/rails db:migrate              # apply pending migrations
bin/rails db:migrate:status       # what's applied vs. pending
bin/rails db:rollback             # undo last migration
bin/rails db:seed                 # run db/seeds.rb
bin/rails db:reset                # drop + create + load schema + seed
bin/rails db:prepare              # create-if-missing + migrate (safe default)
```

### 8.5 `web-console` — REPL on error pages

When the app raises in development, Rails renders an error page. Scroll to the bottom — there's an interactive Ruby prompt scoped to the failure point. You can inspect `params`, the local variables, `request`, anything. It's invaluable for debugging.

Look for `gem "web-console"` in `Gemfile:61`. It's a dev-only dependency.

### 8.6 Security & lint helpers (Rails 8 default suite)

Rails 8 ships these in `Gemfile:46-56`. Run each periodically:

```sh
bin/brakeman               # static security scanner (SQL injection, XSS, etc.)
bin/bundler-audit          # checks gems against the known-CVE database
bin/rubocop                # style + minor correctness; uses rails-omakase ruleset
```

CI should run all three on every PR. Locally, run them before pushing.

### 8.7 Useful console one-liners

```ruby
# Show every callback on a model
Post.send(:_validation_callbacks).map(&:filter)

# Find the slow query offenders
ActiveRecord::Base.logger = Logger.new(STDOUT)
Post.recent.with_author.limit(10).to_a    # logs the SQL inline

# Dump every route helper with its path
Rails.application.routes.named_routes.helpers.first(10)

# Where is a method defined?
ada.method(:posts).source_location
# => ["/.../activerecord-8.1.3/lib/active_record/.../collection_association.rb", 123]
```

That last one — `source_location` — is the killer feature. Any time you're staring at a Rails method and wondering where it lives, `obj.method(:name).source_location` will tell you the exact file and line.

---

---

## Glossary cheat-sheet

| Term | What it means |
| --- | --- |
| **gem** | A Ruby library, distributed via rubygems.org. Like an npm package. |
| **Bundler / Gemfile** | Manages your app's gems. Like package.json + npm. Run `bundle install` after editing Gemfile. |
| **Rake task** | A scripted command. `bin/rails db:migrate` is a rake task. |
| **migration** | A versioned, reversible change to the database schema. |
| **fixture** | Sample data used in tests. Lives in `test/fixtures/`. |
| **partial** | A reusable view fragment. File name starts with `_` (e.g. `_post.html.erb`). |
| **concern** | A module mixed into models or controllers to share behavior. Lives in `app/{models,controllers}/concerns/`. |
| **service object** | A plain Ruby class that holds business logic too complex to fit in a model. Not generated by Rails; convention. |
| **importmap** | Rails 8's default way of loading JS without bundling — browser-native ES modules. See `config/importmap.rb`. |
| **Hotwire** | Umbrella name for Turbo (HTML-over-the-wire) + Stimulus (sprinkles of JS). Default in Rails 8. |
| **Propshaft** | Rails 8's default asset pipeline (replaces Sprockets). Serves your CSS/JS/images. |
| **Solid Queue / Cache / Cable** | Rails 8's default backends for jobs, caching, and websockets — all backed by your SQLite (or Postgres) database, no Redis required. |

---

## Where to look when you're stuck

- Rails Guides: <https://guides.rubyonrails.org/> — read these one section at a time. The "Active Record Basics," "Action Controller Overview," and "Active Record Query Interface" guides are the most useful first three.
- Rails API: <https://api.rubyonrails.org/> — searchable method-level docs.
- Hotwire docs: <https://hotwired.dev/>
- This repo: `bin/rails routes` and `bin/rails console` are your friends.

# LEARNING.md — How to read this codebase

This is a reading guide, not API docs. Follow the sections in order. Each section explains a concept and points to the file (and often the line) where you can see it for real.

The goal: by the time you've read all 8 sections, you'll be able to read any Rails codebase without getting lost.

> **Status:** Sections 1 and 2 are written. Sections 3–8 are skeletons today and will grow as the app grows (Phase 1 fills Section 3 & 4, Phase 2 fills 5 & 6, etc.).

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

## 3. Models & ActiveRecord — *(Phase 2)*

To be filled in after we create the `User` and `Post` models. Will cover:

- Conventions: table names, primary keys, timestamps
- `belongs_to`, `has_many`, `has_many :through`
- Validations
- Scopes (named queries)
- Callbacks
- Polymorphic associations (the `Like` model)
- Self-referential associations (the `Follow` model)

---

## 4. Controllers, sessions, strong params — *(Phase 1)*

To be filled in after we run `bin/rails generate authentication`. Will cover:

- `before_action` filters
- `params.require(...).permit(...)` strong parameters
- Sessions and how the generated `Authentication` concern stores who's logged in
- Common patterns: `current_user`, `authenticate_user!`
- Status codes, redirects, and `render`

---

## 5. Views, partials, layouts, Hotwire — *(Phase 6)*

To be filled in after we add the `_post.html.erb` partial. Will cover:

- ERB tag forms (`<% %>` vs. `<%= %>`)
- Partials (`render "post"`) and partial collections (`render @posts`)
- Form helpers (`form_with model: @post`)
- `link_to` and route helpers
- Turbo Frames — the one demo on the like button

---

## 6. Migrations & the schema — *(Phase 1)*

To be filled in. Will cover:

- What `db/schema.rb` is vs. what migrations are
- Generating a migration (`bin/rails generate migration AddUsernameToUsers username:string`)
- `bin/rails db:migrate`, `db:rollback`, `db:reset`
- Adding/removing columns, indexes, foreign keys

---

## 7. Tests — *(Phase 1)*

To be filled in. Will cover:

- Minitest structure (Rails' default)
- Fixtures (`test/fixtures/`)
- Where each test type lives (`test/models/`, `test/controllers/`, `test/system/`)
- Running specific tests: `bin/rails test test/models/post_test.rb`

---

## 8. The console, runner, and other tools — *(Phase 2)*

To be filled in. Will cover:

- `bin/rails console` — load your app into IRB; play with models live
- `bin/rails runner` — run a one-off Ruby script with the app loaded
- `bin/rails routes -g posts` — filter routes by name
- The `web-console` gem — debug REPL on error pages
- `brakeman`, `bundler-audit`, `rubocop-rails-omakase` — the security/lint suite Rails ships with by default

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

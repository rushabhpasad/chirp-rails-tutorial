# AGENTS.md

Working conventions for AI-assisted (and human) development on this repo. Read [`README.md`](README.md) for what Chirp is and how to boot it; read [`LEARNING.md`](LEARNING.md) if you're new to Rails. This file is the operational layer: how we make changes here without breaking things.

---

## Project context

Chirp is a learning-first Rails 8 app. Code quality matters because the codebase **is** the curriculum — anyone reading a file should see idiomatic Rails. Avoid clever shortcuts that wouldn't show up in a real production app, and don't paper over framework conventions with comments — the comments rot, the conventions don't.

When in doubt:

- Prefer **explicit over magic** (the user's stated architecture preference).
- Prefer **convention over invention** (Rails-the-framework's). When those two collide, pick convention and add a one-line comment explaining why.

---

## Commands you'll run constantly

| Command | What it does |
| --- | --- |
| `bin/dev` | Boots `rails server` + Tailwind watcher (Foreman, `Procfile.dev`) |
| `bin/rails console` | REPL with the app loaded; sandbox with `--sandbox` to auto-rollback |
| `bin/rails routes -g <pattern>` | Filter routes — faster than reading `config/routes.rb` |
| `bin/rails db:migrate` / `db:rollback` / `db:reset` | Schema lifecycle |
| `bin/rails db:seed` | Idempotent seed (3 users, follows, posts, likes, comments, hashtags) |
| `bin/rails test` | Full Minitest suite, parallel |
| `bin/brakeman` / `bin/bundler-audit` / `bin/rubocop` | Security + lint |

If `ruby` / `rails` aren't on your PATH, prefix any command with:

```sh
PATH="/opt/homebrew/opt/ruby/bin:/opt/homebrew/lib/ruby/gems/4.0.0/bin:$PATH"
```

or add those exports to `~/.zshrc` once.

---

## Stack constraints

- **Ruby 4.0.x**, **Rails 8.1.x**. Don't bump major versions without a deliberate migration plan.
- **SQLite 3** in dev, test, and (currently) production. If you switch to Postgres for production, do it in a dedicated PR — touches `Gemfile`, `config/database.yml`, and CI.
- **Solid Cache / Queue / Cable** — no Redis dependency. Background jobs go through Solid Queue (`bin/jobs`). Don't add Sidekiq unless the workload justifies it.
- **Minitest, not RSpec.** New tests follow existing patterns in `test/models/` and `test/controllers/`.
- **Hotwire (Turbo + Stimulus)** is the JS layer. No React, no Vue. Reach for Stimulus only when Turbo Drive + Frames + Streams aren't enough.
- **Tailwind via `tailwindcss-rails`** — no custom CSS files. Utility classes in templates.
- **Propshaft + importmap** — no Webpack, no Vite, no `node_modules/`.

---

## Conventions in this codebase

### Models

- One declaration order: constants → `has_secure_password` → associations → `normalizes` → `validates` → `scope` → callbacks → public methods → `private` → private methods. See `app/models/user.rb` and `app/models/post.rb` for the template.
- **`normalizes`** is the right place for input cleanup (downcase email, strip whitespace). Don't sprinkle `.strip.downcase` through callers.
- **Validations** live on the model. **Strong params** live on the controller. They're not redundant — strong params is an authorization boundary; validations are a data-integrity boundary.
- **`scope`** for chainable named queries. **Class methods** for finders that return non-relations.
- For uniqueness constraints, pair the model-level `validates … uniqueness:` with a DB-level unique index in the migration. Validations alone race; the index closes the race.
- **Callbacks** — prefer `after_create_commit` over `after_create` (post-transaction, no orphans on rollback). Use callbacks for invariants the model itself owns (hashtag extraction, derived columns); use service objects / jobs for side effects that belong to a caller (mailers, external API calls).

### Controllers

- All extend `ApplicationController`, which includes the `Authentication` concern. Authentication is **required by default**; opt out per-action with `allow_unauthenticated_access only: %i[ … ]`.
- **Scope lookups through associations to enforce authorization**: `Current.user.posts.find(params[:id])` returns 404 if the post isn't ours. Don't `Post.find(params[:id])` and then check ownership separately — easy to forget.
- **`render … status: :unprocessable_entity`** on the failure branch of create/update. Without the 422, Turbo treats the response as a successful navigation and won't re-render the form.
- **`button_to`** for destructive actions; never `link_to … method: :delete`.
- Strong params lists are narrow on purpose — `settings_params` deliberately omits `:password` and `:email_address`. Don't widen.
- Polymorphic dispatch (see `LikesController`): inspect URL params (`params[:post_id]` vs `params[:comment_id]`) and load the appropriate parent. Don't pass the type via form params — URL is the source of truth.

### Views

- **Partials**: `_thing.html.erb`. Render as `render @things` for collections; `render "namespace/partial", local: value` for explicit cases.
- **Render partials from another controller's flow** — use absolute paths (`render "posts/post"`, not `render "post"`), or the lookup falls back to `<current_controller>/_post` first and fails.
- **`form_with model: @x`** infers method + URL. Don't hardcode the URL unless you need a non-default endpoint (e.g., sign-up at `/sign_up`, not `/users`).
- **`linkify_hashtags`** scans the **raw** text first, then escapes the non-tag chunks. Never escape user input first and then run regex over it — escape sequences like `&#39;` get false-matched.
- **Turbo Frames**: wrap with `turbo_frame_tag "<stable_id>"`. The destination of any redirect inside the frame must also render the same frame ID. We use this on the like button — see `app/views/likes/_button.html.erb`.

### Routes

- One block in `config/routes.rb`. Group with comments (`# --- Posts ---`). No engines, no `concern :`.
- Custom URLs (`/sign_up`, `/@:username`, `/tags/:name`) use named routes with `as:`. Don't reach for raw paths in views.
- Nested resources for things that genuinely belong to a parent (comments under posts, likes under both). Don't nest more than one level.

### Tests

- Each model gets a `test/models/<name>_test.rb`. Each controller gets a `test/controllers/<name>_controller_test.rb`.
- New behavior ships with tests in the same commit, not a follow-up.
- Use `sign_in_as(user)` (from `test/test_helpers/session_test_helper.rb`) when authentication is required.
- **`assert_response :not_found` works; `assert_raises(ActiveRecord::RecordNotFound)` does not** — integration tests render 404 instead of re-raising. Don't expect exceptions to propagate.
- Fixtures live in `test/fixtures/*.yml`. Polymorphic fixtures use `attr: row_name (ClassName)` syntax (see `test/fixtures/likes.yml`).
- File-upload tests need a real file in `test/fixtures/files/`. ActiveStorage re-detects content type from bytes, so faking the `Content-Type` header isn't enough — use a genuinely-different fixture (`not_an_image.txt`).
- **Don't test Rails itself.** No need to verify `has_many` returns associated records.

### Commits

- Conventional commits: `feat(scope):`, `fix(scope):`, `chore:`, `refactor:`, `docs:`, `test:`, `style:`, `ci:`, `build:`.
- Subject line ≤ 70 chars. Body explains the *why*. PRs stay small and focused.
- Never commit `config/master.key`, `.env*`, or anything matching `**/secrets*`.
- New behavior + its tests + any doc updates ship together. Don't split a feature across commits unless the split is genuinely logical.

---

## Where things live (one-line tour)

- `app/models/user.rb` — auth, follows, avatars, validations. The heaviest model and the right one to read first.
- `app/models/post.rb` — body, hashtag-parser callback, scopes.
- `app/models/like.rb` — polymorphic `belongs_to`. Tiny but pedagogically dense.
- `app/controllers/likes_controller.rb` — polymorphic dispatch via URL params.
- `app/controllers/concerns/authentication.rb` — generated by Rails 8 auth. Don't edit unless you need to change the session model.
- `app/views/likes/_button.html.erb` — the Turbo Frame example.
- `app/helpers/application_helper.rb` — `avatar_tag` and `linkify_hashtags`.
- `db/seeds.rb` — idempotent, safe to re-run.

---

## Common pitfalls (real bugs that bit us during the build)

1. **ERB `<%# … %>` doesn't escape nested `<%= … %>`.** Multi-line comment blocks with example ERB inside got parsed for real. Use one comment per line.
2. **HTML-escape-then-regex matches escape sequences.** `&#39;` in escaped text looks like `#39` to a hashtag regex. Scan raw text, then escape the non-match chunks individually.
3. **`avatar.purge_later` on an unsaved blob throws `ActiveJob::SerializationError`.** When validation rejects an upload, use `avatar.detach` (in-memory) instead.
4. **`render "post"` from `CommentsController#create` (re-rendering `posts/show`) looks for `comments/_post`.** Use the absolute path `render "posts/post"`.
5. **Integration tests don't re-raise `ActiveRecord::RecordNotFound`.** They render 404. Assert on status, not on exception.

---

## What NOT to do here

- Don't add Devise. Rails 8 built-in auth is the teaching example.
- Don't add Sidekiq. Solid Queue is the teaching example.
- Don't switch to RSpec. Minitest is the teaching example.
- Don't introduce a JS bundler (Webpack, Vite, esbuild). Importmap is the teaching example.
- Don't add helper gems for things Rails ships (FactoryBot, Pundit, ActiveAdmin). The whole point is to see Rails do it.
- Don't write inline comments explaining what well-named Ruby does. Comments are for **non-obvious why** only — surprising constraints, weird workarounds, performance-critical paths. See `app/models/post.rb` for the bar.
- Don't expand scope (DMs, retweets, OAuth, real email delivery) without a deliberate phase added to the spec. The build plan in the spec is closed.

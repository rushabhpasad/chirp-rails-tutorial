# Chirp 🐦

A small but real Rails 8 app that exists to teach Ruby and Rails by reading code. Mini-Twitter shaped: users sign up, post, follow each other, comment, like (polymorphically), use hashtags, and upload avatars.

If you're new to Ruby or Rails, **read [`LEARNING.md`](LEARNING.md) alongside the code.** It's the curriculum; the codebase is the worked example.

---

## What's in here

- **Auth** — Rails 8 built-in (`bin/rails generate authentication`), session-backed, no Devise
- **Posts** — 280 chars, hashtag parsing via `after_create_commit`, deletable by author only
- **Follows** — self-referential `has_many :through`; timeline filtered to followed-users-plus-self when signed in
- **Comments + Likes** — likes are polymorphic on both posts and comments
- **Hashtags** — parsed from post body via regex + callback, browseable at `/tags/:name`
- **Avatars** — ActiveStorage with named variants (`:thumb`, `:medium`) and content-type validation
- **One Turbo Frame** — like buttons update in place without a full page reload
- **92 Minitest tests** covering models, controllers, and the auth + sign-up flow

The full domain model and reading order live in [`LEARNING.md`](LEARNING.md). Conventions, command cheat-sheet, and AI-assistant notes are in [`AGENTS.md`](AGENTS.md).

---

## Tech stack

| Layer | Choice |
| --- | --- |
| Ruby | 4.0.x |
| Rails | 8.1.x |
| Database | SQLite 3 (production-viable in Rails 8) |
| Cache / Queue / Cable | Solid Cache, Solid Queue, Solid Cable (all DB-backed) |
| Assets | Propshaft + Tailwind CSS (`tailwindcss-rails`) + importmap |
| JS | Hotwire (Turbo + Stimulus) |
| Tests | Minitest |
| Deploy | Kamal (config scaffolded, not exercised here) |

---

## Building

1. **Ruby 4.0.x** — install via `brew install ruby` (this repo was built against the Homebrew-supplied Ruby 4.0.3). Put it on `PATH`:

   ```sh
   # add to ~/.zshrc
   export PATH="/opt/homebrew/opt/ruby/bin:$PATH"
   export PATH="/opt/homebrew/lib/ruby/gems/4.0.0/bin:$PATH"
   ```

   Alternatively use `mise`, `rbenv`, or `asdf` and pin to the version in `.ruby-version`.

2. **Install gems:**

   ```sh
   bundle install
   ```

3. **Create + migrate the database, load seed data:**

   ```sh
   bin/rails db:prepare      # creates SQLite DB(s) and runs pending migrations
   bin/rails db:seed         # 3 users, 6 posts, follows, comments, likes, hashtags
   ```

---

## Running

```sh
bin/dev
```

`bin/dev` uses Foreman to start two processes in parallel (`Procfile.dev`):

- `web:` — `bin/rails server` on <http://localhost:3000>
- `css:` — `bin/rails tailwindcss:watch` (recompiles `app/assets/builds/application.css` on save)

To run just Rails without the CSS watcher:

```sh
bin/rails server
```

### Seeded test users

Sign in at <http://localhost:3000/session/new> with any of these — password is `secret123`:

| Email | Username |
| --- | --- |
| `ada@example.com` | `ada` (has a seeded avatar) |
| `linus@example.com` | `linus` |
| `grace@example.com` | `grace` |

The follow graph is `ada → linus → grace → ada` so all three users have a non-empty timeline.

### Tests

```sh
bin/rails test                            # full suite (parallel by default)
bin/rails test test/models/post_test.rb   # one file
bin/rails test test/models/post_test.rb:25  # one test by line number
```

### Security & lint

```sh
bin/brakeman           # static security analysis
bin/bundler-audit      # CVE check on dependencies
bin/rubocop            # Rails-omakase style
```

---

## Deploying

The app is scaffolded with **[Kamal](https://kamal-deploy.org)** — Rails 8's official zero-downtime container-based deployer — but **deployment has not been exercised in this repo.** Configuration lives in `config/deploy.yml` and secrets in `.kamal/secrets`. You'd need to:

1. Fill in your server IP, registry credentials, and any production env vars in `config/deploy.yml` + `.kamal/secrets`.
2. Set the `RAILS_MASTER_KEY` env var on the target host (or copy `config/master.key` — keep it out of git).
3. First-time setup:

   ```sh
   bin/kamal setup
   ```

4. Subsequent deploys:

   ```sh
   bin/kamal deploy
   ```

5. Logs / rollback:

   ```sh
   bin/kamal app logs -f
   bin/kamal rollback
   ```

If you're targeting **Heroku** or **Fly.io** instead, both work with this stack — you'd add a `Procfile` and either a `bin/render-build` or `fly.toml`. SQLite is fine for hobby deployments; switch to Postgres (`gem "pg"`) by editing `Gemfile` and `config/database.yml` if you want anything more serious.

### Production things to do before going live

- Rotate `config/master.key` (it's currently a dev-only generated key).
- Configure outbound mail (the password reset mailer uses the `:test` adapter today — emails are printed to logs, not sent).
- Configure a real ActiveStorage backend (S3 / GCS) instead of disk in `config/storage.yml` if you want avatars to survive deploys.
- Pin runtime dependencies and rerun `bin/brakeman` + `bin/bundler-audit` as part of CI.

---

## Project layout

```
app/
  controllers/      sessions, passwords, users, posts, comments, likes, follows, hashtags
  models/           user, session, current, post, comment, like, follow, hashtag, post_hashtag
  views/            erb templates + partials (_post, _comment, _flash, _errors, likes/_button, follows/_button)
  helpers/          avatar_tag, linkify_hashtags
config/
  routes.rb         single source of truth for URL surface
  storage.yml       ActiveStorage backend(s)
  deploy.yml        Kamal config
db/
  migrate/          versioned schema changes
  schema.rb         canonical schema (regenerated; do not hand-edit)
  seeds.rb          idempotent dev/test seed
test/
  models/           Minitest, ActiveSupport::TestCase
  controllers/      Minitest, ActionDispatch::IntegrationTest
  fixtures/         YAML sample data loaded into the test DB
LEARNING.md         the reading-order curriculum (8 sections)
AGENTS.md           conventions for AI-assisted dev work
```

---

## License

Educational use. No license attached.

class CreateFollows < ActiveRecord::Migration[8.1]
  def change
    create_table :follows do |t|
      # Both columns FK to the same users table — that's what makes this self-referential.
      # `to_table: :users` overrides the default (which would look for a `followers` table).
      t.references :follower, null: false, foreign_key: { to_table: :users }
      t.references :followed, null: false, foreign_key: { to_table: :users }

      t.timestamps
    end

    # Composite unique index — a user can follow another user at most once.
    add_index :follows, [:follower_id, :followed_id], unique: true
  end
end

class CreateLikes < ActiveRecord::Migration[8.1]
  def change
    create_table :likes do |t|
      t.references :user, null: false, foreign_key: true

      # Polymorphic = two columns (likeable_type, likeable_id).
      # `:references … polymorphic: true` adds both plus an index on the pair.
      # No DB-level foreign key because the target table varies row-to-row.
      t.references :likeable, polymorphic: true, null: false

      t.timestamps
    end

    # A given user can like a given target at most once.
    add_index :likes, [:user_id, :likeable_type, :likeable_id], unique: true,
              name: "index_likes_on_user_and_likeable"
  end
end

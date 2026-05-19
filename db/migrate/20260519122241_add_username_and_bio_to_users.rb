class AddUsernameAndBioToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :username, :string, null: false
    add_column :users, :bio,      :text

    add_index :users, :username, unique: true
  end
end

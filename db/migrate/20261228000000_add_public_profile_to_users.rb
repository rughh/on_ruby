class AddPublicProfileToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :public_profile, :boolean, default: true, null: false
  end
end

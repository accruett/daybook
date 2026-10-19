class AddLastActiveAtToUsers < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    add_column :users, :last_active_at, :datetime
    add_index :users, :last_active_at, algorithm: :concurrently
  end
end

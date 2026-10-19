class AddUsernameToUsers < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    add_column :users, :username, :string
    add_index :users, :username, unique: true, algorithm: :concurrently
    change_column_null :users, :email_address, true
  end
end

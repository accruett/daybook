class CreateUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :name, null: false
      t.string :email_address, null: false
      t.string :password_digest, null: false
      t.datetime :email_confirmed_at
      t.boolean :is_admin, default: false

      t.timestamps
    end
    add_index :users, :email_address, unique: true
  end
end

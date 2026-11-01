class AddGettingStartedToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :getting_started, :jsonb, default: {}, null: false
  end
end

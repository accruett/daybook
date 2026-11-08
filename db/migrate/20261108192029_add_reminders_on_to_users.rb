class AddRemindersOnToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :reminders_on, :boolean, default: false, null: false
  end
end

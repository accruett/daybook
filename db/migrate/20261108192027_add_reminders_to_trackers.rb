class AddRemindersToTrackers < ActiveRecord::Migration[8.1]
  def change
    add_column :trackers, :reminders, :jsonb, default: [], null: false
  end
end

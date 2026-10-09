class CreateTrackerSubscriptions < ActiveRecord::Migration[8.1]
  def change
    create_table :tracker_subscriptions do |t|
      t.references :user, null: false, foreign_key: true, index: false
      t.references :tracker, null: false, foreign_key: true
      t.boolean :active, null: false, default: true
      # First day the tracker was switched on; earlier days aren't counted as missed.
      t.date :started_on, null: false

      t.timestamps

      t.index %i[ user_id tracker_id ], unique: true
    end
  end
end

class CreateEntries < ActiveRecord::Migration[8.1]
  def change
    create_table :entries do |t|
      t.references :tracker_subscription, null: false, foreign_key: true, index: false
      t.date :logged_on, null: false
      t.jsonb :data, null: false, default: {}
      t.text :note

      t.timestamps

      t.index %i[ tracker_subscription_id logged_on ]
      t.check_constraint "jsonb_typeof(data) = 'object'", name: "entries_data_is_object"
    end
  end
end

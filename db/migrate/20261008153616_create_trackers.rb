class CreateTrackers < ActiveRecord::Migration[8.1]
  def change
    create_table :trackers do |t|
      # Null for the built-in catalogue; set for trackers a user makes themselves.
      t.references :user, null: true, foreign_key: true, index: false
      t.string :key, null: false
      t.string :name, null: false
      t.text :description
      t.string :section, null: false, default: "habit"
      t.string :icon, null: false
      t.string :color, null: false
      t.integer :position, null: false, default: 0
      t.jsonb :fields, null: false, default: []

      t.timestamps

      # NULLS NOT DISTINCT: built-in keys are unique across the catalogue too.
      t.index %i[ user_id key ], unique: true, nulls_not_distinct: true
      t.check_constraint "jsonb_typeof(fields) = 'array'", name: "trackers_fields_is_array"
      t.check_constraint "section IN ('habit', 'finance')", name: "trackers_section_valid"
      t.check_constraint "color IN ('green', 'blue', 'violet', 'orange', 'red', 'teal')",
        name: "trackers_color_valid"
    end
  end
end

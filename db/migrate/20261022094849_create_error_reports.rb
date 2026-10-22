class CreateErrorReports < ActiveRecord::Migration[8.1]
  def change
    create_table :error_reports do |t|
      t.string :fingerprint, null: false
      t.string :exception_class, null: false
      t.text :backtrace
      t.string :source
      t.jsonb :context, null: false, default: {}
      t.integer :occurrences, null: false, default: 1
      t.datetime :first_seen_at, null: false
      t.datetime :last_seen_at, null: false
      t.datetime :notified_at

      t.timestamps
    end
    add_index :error_reports, :fingerprint, unique: true
    add_index :error_reports, :last_seen_at
  end
end

class CreateBudgets < ActiveRecord::Migration[8.1]
  def change
    create_table :budgets do |t|
      t.references :user, null: false, foreign_key: true, index: false
      t.date :month, null: false
      t.decimal :amount, precision: 12, scale: 2, null: false
      t.jsonb :categories, null: false, default: {}

      t.timestamps
    end
    add_index :budgets, %i[ user_id month ], unique: true
  end
end

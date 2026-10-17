class CreateAgentRequests < ActiveRecord::Migration[8.1]
  def change
    create_table :agent_requests do |t|
      t.references :user, null: false, foreign_key: true
      t.string :provider, null: false
      t.string :model
      t.text :message
      t.text :reply
      t.jsonb :transcript
      t.integer :input_tokens
      t.integer :output_tokens
      t.decimal :cost, precision: 12, scale: 8
      t.string :error

      t.timestamps
    end
  end
end

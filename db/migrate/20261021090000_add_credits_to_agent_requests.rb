class AddCreditsToAgentRequests < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    add_column :agent_requests, :credits, :integer, null: false, default: 0
    add_index :agent_requests, [ :user_id, :created_at ], algorithm: :concurrently
  end
end

class AddAskedToAgentRequests < ActiveRecord::Migration[8.1]
  def change
    add_column :agent_requests, :asked, :boolean, null: false, default: false
  end
end

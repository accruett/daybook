class AllowNullUserOnAgentRequests < ActiveRecord::Migration[8.1]
  def change
    change_column_null :agent_requests, :user_id, true
  end
end

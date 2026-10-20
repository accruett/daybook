class AddConversationToAgentRequests < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    add_reference :agent_requests, :conversation, index: { algorithm: :concurrently }
    add_foreign_key :agent_requests, :agent_requests, column: :conversation_id, validate: false
  end
end

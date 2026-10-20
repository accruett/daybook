class ValidateAgentRequestsConversationForeignKey < ActiveRecord::Migration[8.1]
  def change
    validate_foreign_key :agent_requests, column: :conversation_id
  end
end

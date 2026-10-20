# == Schema Information
#
# Table name: agent_requests
# Database name: primary
#
#  id              :bigint           not null, primary key
#  cost            :decimal(12, 8)
#  error           :string
#  input_tokens    :integer
#  message         :text
#  model           :string
#  output_tokens   :integer
#  provider        :string           not null
#  reply           :text
#  transcript      :jsonb
#  created_at      :datetime         not null
#  updated_at      :datetime         not null
#  conversation_id :bigint
#  user_id         :bigint
#
# Indexes
#
#  index_agent_requests_on_conversation_id  (conversation_id)
#  index_agent_requests_on_user_id          (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (conversation_id => agent_requests.id)
#  fk_rails_...  (user_id => users.id)
#
class AgentRequest < ApplicationRecord
  PROVIDERS = {
    "anthropic" => { name: "Claude", model: "claude-haiku-4-5", icon: "bi-claude" },
    "openai" => { name: "ChatGPT", model: "gpt-6-luna", icon: "bi-openai" },
    "gemini" => { name: "Gemini", model: "gemini-3.5-flash-lite", icon: "bi-google" }
  }.freeze

  belongs_to :user, optional: true
  belongs_to :conversation, class_name: "AgentRequest", optional: true
  has_many :follow_ups, class_name: "AgentRequest", foreign_key: :conversation_id
  has_many :entries, -> { agent }, foreign_key: :source_id

  validates :provider, inclusion: { in: PROVIDERS.keys }
end

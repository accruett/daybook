# == Schema Information
#
# Table name: agent_requests
# Database name: primary
#
#  id              :bigint           not null, primary key
#  asked           :boolean          default(FALSE), not null
#  cost            :decimal(12, 8)
#  credits         :integer          default(0), not null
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
#  index_agent_requests_on_conversation_id         (conversation_id)
#  index_agent_requests_on_user_id                 (user_id)
#  index_agent_requests_on_user_id_and_created_at  (user_id,created_at)
#
# Foreign Keys
#
#  fk_rails_...  (conversation_id => agent_requests.id)
#  fk_rails_...  (user_id => users.id)
#
class AgentRequest < ApplicationRecord
  MAX_FOLLOW_UPS = 3
  MAX_TOOL_CALLS = 10

  PROVIDERS = {
    "anthropic" => {
      name: "Claude", model: "claude-haiku-5-5", icon: "bi-claude", credits: 1,
      pricing: { text_tokens: { standard: {
        input_per_million: 0.10, output_per_million: 0.50, cache_read_input_per_million: 0.01
      } } }
    },
    "openai" => {
      name: "ChatGPT", model: "gpt-6-luna", icon: "bi-openai", credits: 1,
      pricing: { text_tokens: { standard: {
        input_per_million: 0.1, output_per_million: 0.5, cache_read_input_per_million: 0.01
      } } }
    },
    "gemini" => {
      name: "Gemini", model: "gemini-3.5-flash-lite", icon: "bi-google", credits: 1,
      pricing: { text_tokens: { standard: {
        input_per_million: 0.3, output_per_million: 2.5, cache_read_input_per_million: 0.03
      } } }
    }
  }.freeze

  belongs_to :user, optional: true
  belongs_to :conversation, class_name: "AgentRequest", optional: true
  has_many :follow_ups, class_name: "AgentRequest", foreign_key: :conversation_id
  has_many :entries, -> { agent }, foreign_key: :source_id

  validates :provider, inclusion: { in: PROVIDERS.keys }

  def follow_ups_left
    MAX_FOLLOW_UPS - follow_ups.where(error: nil).count
  end
end

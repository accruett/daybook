# == Schema Information
#
# Table name: agent_requests
# Database name: primary
#
#  id            :bigint           not null, primary key
#  cost          :decimal(12, 8)
#  error         :string
#  input_tokens  :integer
#  message       :text
#  model         :string
#  output_tokens :integer
#  provider      :string           not null
#  reply         :text
#  transcript    :jsonb
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#  user_id       :bigint
#
# Indexes
#
#  index_agent_requests_on_user_id  (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (user_id => users.id)
#
class AgentRequest < ApplicationRecord
  DAILY_LIMIT = 2
  PROVIDERS = {
    "anthropic" => { name: "Claude", model: "claude-haiku-4-5", icon: "bi-claude" },
    "openai" => { name: "ChatGPT", model: "gpt-6-luna", icon: "bi-openai" },
    "gemini" => { name: "Gemini", model: "gemini-3.5-flash-lite", icon: "bi-google" }
  }.freeze

  belongs_to :user, optional: true
  has_many :entries, -> { agent }, foreign_key: :source_id

  validates :provider, inclusion: { in: PROVIDERS.keys }

  scope :today, -> { where(created_at: Time.current.all_day) }
end

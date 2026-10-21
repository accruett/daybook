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
FactoryBot.define do
  factory :agent_request do
    user
    provider { "anthropic" }
  end
end

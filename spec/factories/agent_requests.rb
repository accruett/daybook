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
#  user_id       :bigint           not null
#
# Indexes
#
#  index_agent_requests_on_user_id  (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (user_id => users.id)
#
FactoryBot.define do
  factory :agent_request do
    user
    provider { "anthropic" }
  end
end

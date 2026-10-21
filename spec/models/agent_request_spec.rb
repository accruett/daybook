require "rails_helper"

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
RSpec.describe AgentRequest, type: :model do
  it { is_expected.to belong_to(:user).optional }
  it { is_expected.to belong_to(:conversation).class_name("AgentRequest").optional }
  it { is_expected.to validate_inclusion_of(:provider).in_array(%w[ anthropic openai gemini ]) }

  it "prices input, output and cache reads for every provider" do
    AgentRequest::PROVIDERS.each_value do |provider|
      expect(provider[:pricing][:text_tokens][:standard]).to include(
        input_per_million: a_value > 0, output_per_million: a_value > 0,
        cache_read_input_per_million: a_value > 0
      )
    end
  end

  describe "#entries" do
    it "has only the agent entries it created" do
      request = create(:agent_request)
      subscription = create(:tracker_subscription, user: request.user)
      logged = create(:entry, tracker_subscription: subscription, source: "agent",
        source_id: request.id)
      create(:entry, tracker_subscription: subscription, source: "mcp", source_id: request.id)

      expect(request.entries).to contain_exactly(logged)
    end
  end

  describe "#follow_ups" do
    it "has the requests that continue its conversation" do
      first = create(:agent_request)
      follow_up = create(:agent_request, user: first.user, conversation: first)
      create(:agent_request, user: first.user)

      expect(first.follow_ups).to contain_exactly(follow_up)
    end
  end
end

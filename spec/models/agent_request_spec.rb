require "rails_helper"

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
RSpec.describe AgentRequest, type: :model do
  include ActiveSupport::Testing::TimeHelpers

  it { is_expected.to belong_to(:user).optional }
  it { is_expected.to validate_inclusion_of(:provider).in_array(%w[ anthropic openai gemini ]) }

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

  describe ".today" do
    it "counts only requests made today" do
      travel_to(Time.zone.local(2026, 10, 8, 9)) do
        create(:agent_request, created_at: 1.day.ago)
        today = create(:agent_request)

        expect(described_class.today).to contain_exactly(today)
      end
    end
  end
end

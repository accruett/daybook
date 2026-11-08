require 'rails_helper'

# == Schema Information
#
# Table name: users
# Database name: primary
#
#  id                      :bigint           not null, primary key
#  ai_provider             :string
#  email_address           :string
#  email_confirmed_at      :datetime
#  getting_started         :jsonb            not null
#  is_admin                :boolean          default(FALSE)
#  last_active_at          :datetime
#  name                    :string           not null
#  password_digest         :string           not null
#  recovery_codes_saved_at :datetime
#  reminders_on            :boolean          default(FALSE), not null
#  username                :string
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#
# Indexes
#
#  index_users_on_email_address   (email_address) UNIQUE
#  index_users_on_last_active_at  (last_active_at)
#  index_users_on_username        (username) UNIQUE
#
RSpec.describe User, type: :model do
  include ActiveSupport::Testing::TimeHelpers

  subject(:user) { build(:user) }

  describe "associations" do
    it { is_expected.to have_many(:access_grants).dependent(:delete_all) }
    it { is_expected.to have_many(:access_tokens).dependent(:delete_all) }
    it { is_expected.to have_many(:agent_requests) }
  end

  describe "destroying" do
    it "keeps the user's Accru AI usage without who sent it or what they wrote" do
      user = create(:user)
      create(:agent_request, user:, model: "claude-haiku-4-5", message: "slept 7h",
        reply: "Logged Sleep.", transcript: [ { role: "user" } ], error: "timeout",
        input_tokens: 900, output_tokens: 40, cost: 0.0003)

      user.destroy!

      expect(AgentRequest.sole).to have_attributes(user_id: nil, message: nil, reply: nil,
        transcript: nil, error: nil, input_tokens: 900, output_tokens: 40,
        cost: BigDecimal("0.0003"))
    end
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_length_of(:name).is_at_most(100) }
    it { is_expected.to validate_presence_of(:email_address) }
    it { is_expected.to validate_uniqueness_of(:email_address).ignoring_case_sensitivity }
    it { is_expected.to allow_value("someone@example.com").for(:email_address) }
    it { is_expected.not_to allow_value("not-an-email").for(:email_address) }
    it { is_expected.to validate_length_of(:password).is_at_least(8) }
    it { is_expected.to allow_values(nil, "anthropic", "openai", "gemini").for(:ai_provider) }
    it { is_expected.not_to allow_value("mistral").for(:ai_provider) }

    context "without an email" do
      subject(:user) { build(:user, :no_email) }

      it { is_expected.to be_valid }
      it { is_expected.to validate_uniqueness_of(:username).ignoring_case_sensitivity }
      it { is_expected.to allow_value("calm-otter-4821").for(:username) }
      it { is_expected.not_to allow_values("calm-otter", "calm-otter-48a1").for(:username) }
      it { is_expected.not_to allow_values(nil, "0").for(:no_email_warning) }

      it "only checks the warning when the account is created" do
        user.save!
        reloaded = described_class.find(user.id)

        expect(reloaded.update(recovery_codes_saved_at: Time.current)).to be(true)
      end
    end

    it "doesn't ask an account with an email to tick the no-email warning" do
      expect(build(:user, no_email_warning: nil)).to be_valid
    end

    it "can't have both an email and a username in the database" do
      user.save!

      expect { user.update_columns(username: "calm-otter-4821") }
        .to raise_error(ActiveRecord::StatementInvalid, /users_email_or_username/)
    end

    it "can't have neither an email nor a username in the database" do
      user.save!

      expect { user.update_columns(email_address: nil) }
        .to raise_error(ActiveRecord::StatementInvalid, /users_email_or_username/)
    end

    it "does not require a password when updating other attributes" do
      user.save!
      reloaded = described_class.find(user.id)

      expect(reloaded.update(name: "New Name")).to be(true)
    end
  end

  describe "admin uniqueness" do
    it "rejects a second admin" do
      create(:user, is_admin: true)

      expect(build(:user, is_admin: true)).not_to be_valid
    end

    it "still allows regular users and updates to the admin once an admin exists" do
      admin = create(:user, is_admin: true)

      expect(build(:user)).to be_valid
      expect(admin.update(name: "Renamed")).to be(true)
    end
  end

  describe "#confirm_email!" do
    it "stamps the confirmation time once" do
      user = create(:user, :unconfirmed)

      user.confirm_email!
      confirmed_at = user.email_confirmed_at
      user.confirm_email!

      expect(user).to be_email_confirmed
      expect(user.reload.email_confirmed_at).to be_within(1.second).of(confirmed_at)
    end
  end

  describe "#mark_active" do
    it "sets last_active_at when it's empty" do
      user = create(:user, last_active_at: nil)

      user.mark_active

      expect(user.reload.last_active_at).to be_within(1.second).of(Time.current)
    end

    it "moves last_active_at to now when it's over a day old" do
      user = create(:user, last_active_at: 2.days.ago)

      user.mark_active

      expect(user.reload.last_active_at).to be_within(1.second).of(Time.current)
    end

    it "leaves last_active_at alone when it's under a day old" do
      user = create(:user, last_active_at: 2.hours.ago)

      expect { user.mark_active }.not_to change { user.reload.last_active_at }
    end
  end

  describe "#credits_month" do
    let(:user) { create(:user, created_at: Time.zone.local(2026, 3, 15, 23, 30)) }

    it "runs from the latest signup anniversary to the next one" do
      travel_to Time.zone.local(2026, 10, 15, 0, 0)
      expect(user.credits_month).to eq(Date.new(2026, 10, 15)...Date.new(2026, 11, 15))

      travel_to Time.zone.local(2026, 10, 14, 23, 59)
      expect(user.credits_month).to eq(Date.new(2026, 9, 15)...Date.new(2026, 10, 15))
    end

    it "starts on the signup day" do
      travel_to Time.zone.local(2026, 3, 15, 23, 45)
      expect(user.credits_month).to eq(Date.new(2026, 3, 15)...Date.new(2026, 4, 15))
    end

    it "falls back to the last day of shorter months without drifting" do
      user = create(:user, created_at: Time.zone.local(2026, 1, 31, 9))

      travel_to Time.zone.local(2026, 3, 1, 9)
      expect(user.credits_month).to eq(Date.new(2026, 2, 28)...Date.new(2026, 3, 31))

      travel_to Time.zone.local(2026, 4, 5, 9)
      expect(user.credits_month).to eq(Date.new(2026, 3, 31)...Date.new(2026, 4, 30))
    end
  end

  describe "#agent_on?" do
    it "is true once an AI is chosen, for no-email accounts from the day they sign up" do
      expect(create(:user)).not_to be_agent_on
      expect(create(:user, ai_provider: "anthropic")).to be_agent_on
      expect(create(:user, :no_email, ai_provider: "anthropic")).to be_agent_on
    end
  end

  describe "#open_agent_conversation" do
    include ActiveSupport::Testing::TimeHelpers

    let(:user) { create(:user, ai_provider: "anthropic") }

    it "is the conversation whose latest turn asked something today" do
      first = create(:agent_request, user:, asked: true)
      expect(user.open_agent_conversation).to eq(first)

      create(:agent_request, user:, conversation: first, asked: true)
      expect(user.open_agent_conversation).to eq(first)

      create(:agent_request, user:, error: "Faraday::TimeoutError")
      expect(user.open_agent_conversation).to eq(first)
    end

    it "is nil once the latest turn asks nothing" do
      first = create(:agent_request, user:, asked: true)
      create(:agent_request, user:, conversation: first)

      expect(user.open_agent_conversation).to be_nil
    end

    it "is nil once it has had its follow-ups" do
      first = create(:agent_request, user:, asked: true)
      AgentRequest::MAX_FOLLOW_UPS.times do
        create(:agent_request, user:, conversation: first, asked: true)
      end

      expect(user.open_agent_conversation).to be_nil
    end

    it "doesn't count failed follow-ups towards them" do
      first = create(:agent_request, user:, asked: true)
      AgentRequest::MAX_FOLLOW_UPS.times do
        create(:agent_request, user:, conversation: first, error: "Faraday::TimeoutError")
      end

      expect(user.open_agent_conversation).to eq(first)
    end

    it "is nil the next day" do
      create(:agent_request, user:, asked: true)

      travel_to(Date.tomorrow.beginning_of_day) do
        expect(user.open_agent_conversation).to be_nil
      end
    end
  end

  describe "#finance_on?" do
    let(:user) { create(:user) }

    it "is true only with an active finance subscription" do
      create(:tracker_subscription, user: user)
      expect(user).not_to be_finance_on

      finance = create(:tracker_subscription, user: user, tracker: create(:tracker, :finance))
      expect(user).to be_finance_on

      finance.update!(active: false)
      expect(user).not_to be_finance_on
    end
  end

  describe "disposable email addresses" do
    it "refuses one on sign-up, including its subdomains" do
      expect(build(:user, email_address: "a@mailinator.com")).not_to be_valid
      subdomain = build(:user, email_address: "a@x.mailinator.com")
      subdomain.validate
      expect(subdomain.errors[:email_address]).to include("can't be a disposable address")
      expect(build(:user, email_address: "a@notmailinator.com")).to be_valid
    end

    it "leaves existing accounts alone" do
      user = create(:user)
      user.update_column(:email_address, "a@mailinator.com")

      expect(user.reload).to be_valid
    end
  end

  describe "normalization" do
    it "strips and downcases the email address" do
      user.email_address = "  Someone@Example.COM "

      expect(user.email_address).to eq("someone@example.com")
    end

    it "strips and downcases the username" do
      user.username = " Calm-Otter-4821 "

      expect(user.username).to eq("calm-otter-4821")
    end

    it "turns spaces, underscores and dots in the username into hyphens" do
      user.username = "calm  otter_4821"

      expect(user.username).to eq("calm-otter-4821")
      expect(User.normalize_value_for(:username, "Calm.Otter 4821")).to eq("calm-otter-4821")
    end
  end
end

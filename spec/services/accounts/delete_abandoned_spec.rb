require "rails_helper"

RSpec.describe Accounts::DeleteAbandoned, type: :service do
  def no_email_user(last_active_at: 1.day.ago, created_at: 1.month.ago,
    recovery_codes_saved_at: created_at)
    create(:user, :no_email, last_active_at:, created_at:, recovery_codes_saved_at:)
  end

  it "deletes a no-email account unused for over 6 months" do
    user = no_email_user(last_active_at: 6.months.ago - 1.day, created_at: 1.year.ago)

    described_class.call

    expect(User.exists?(user.id)).to be(false)
  end

  it "deletes the account's entries and sessions with it" do
    user = no_email_user(last_active_at: 7.months.ago, created_at: 1.year.ago)
    user.sessions.create!
    subscription = create(:tracker_subscription, user:, started_on: Date.current - 7)
    create(:entry, tracker_subscription: subscription)

    described_class.call

    expect(Session.where(user_id: user.id)).to be_empty
    expect(TrackerSubscription.where(user_id: user.id)).to be_empty
    expect(Entry.where(tracker_subscription_id: subscription.id)).to be_empty
  end

  it "keeps the account's Tell Daybook usage without who sent it or what they wrote" do
    user = no_email_user(last_active_at: 7.months.ago, created_at: 1.year.ago)
    create(:agent_request, user:, model: "claude-haiku-4-5", message: "slept 7h",
      reply: "Logged Sleep.", transcript: [ { role: "user" } ], error: "timeout",
      input_tokens: 900, output_tokens: 40, cost: 0.0003)

    described_class.call

    expect(AgentRequest.sole).to have_attributes(user_id: nil, message: nil, reply: nil,
      transcript: nil, error: nil, input_tokens: 900, output_tokens: 40,
      cost: BigDecimal("0.0003"))
  end

  it "keeps a no-email account used in the last 6 months" do
    user = no_email_user(last_active_at: 5.months.ago, created_at: 1.year.ago)

    described_class.call

    expect(User.exists?(user.id)).to be(true)
  end

  it "deletes an unfinished no-email signup over a day old" do
    user = no_email_user(created_at: 25.hours.ago, recovery_codes_saved_at: nil)

    described_class.call

    expect(User.exists?(user.id)).to be(false)
  end

  it "keeps an unfinished no-email signup under a day old" do
    user = no_email_user(last_active_at: 1.hour.ago, created_at: 1.hour.ago,
      recovery_codes_saved_at: nil)

    described_class.call

    expect(User.exists?(user.id)).to be(true)
  end

  it "keeps a finished no-email signup" do
    user = no_email_user(created_at: 2.days.ago)

    described_class.call

    expect(User.exists?(user.id)).to be(true)
  end

  it "never deletes an account with an email" do
    inactive = create(:user, last_active_at: 2.years.ago, created_at: 3.years.ago)
    never_active = create(:user, last_active_at: nil, created_at: 3.years.ago)

    described_class.call

    expect(User.exists?(inactive.id)).to be(true)
    expect(User.exists?(never_active.id)).to be(true)
  end
end

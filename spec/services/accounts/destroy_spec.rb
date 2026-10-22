require "rails_helper"

RSpec.describe Accounts::Destroy, type: :service do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user, name: "Asha Rao", email_address: "asha@example.com") }
  let(:other_user) { create(:user) }
  let(:application) do
    Doorkeeper::Application.create!(name: "claude", confidential: false,
      redirect_uri: "https://claude.example.com/cb")
  end

  before do
    [ user, other_user ].each do |owner|
      owner.sessions.create!
      subscription = create(:tracker_subscription, user: owner, started_on: Date.current - 7)
      create(:entry, tracker_subscription: subscription)
      create(:tracker_subscription, user: owner, tracker: create(:tracker, :custom, user: owner))
      Doorkeeper::AccessGrant.create!(application:, resource_owner_id: owner.id,
        expires_in: 10.minutes, redirect_uri: application.redirect_uri, scopes: "mcp")
      OauthAccessToken.create!(application:, resource_owner_id: owner.id, scopes: "mcp",
        expires_in: 1.hour)
      create(:agent_request, user: owner, model: "claude-haiku-4-5", message: "slept 7h",
        reply: "Logged Sleep.", transcript: [ { role: "user" } ], error: "timeout",
        input_tokens: 900, output_tokens: 40, cost: 0.0003)
    end
  end

  def destroy_account(password: "password")
    described_class.call(user:, password:)
  end

  it "deletes the user and everything linked to them" do
    destroy_account

    expect(User.exists?(user.id)).to be(false)
    expect(Session.where(user_id: user.id)).to be_empty
    expect(TrackerSubscription.where(user_id: user.id)).to be_empty
    expect(Entry.joins(:tracker_subscription).where(tracker_subscriptions: { user_id: user.id }))
      .to be_empty
    expect(Tracker.where(user_id: user.id)).to be_empty
    expect(OauthAccessToken.where(resource_owner_id: user.id)).to be_empty
    expect(Doorkeeper::AccessGrant.where(resource_owner_id: user.id)).to be_empty
    expect(AgentRequest.where(user_id: user.id)).to be_empty
  end

  it "keeps the connected app's client and other users' data" do
    destroy_account

    expect(Doorkeeper::Application.exists?(application.id)).to be(true)
    expect(other_user.sessions.count).to eq(1)
    expect(other_user.entries.count).to eq(1)
    expect(other_user.trackers.count).to eq(1)
    expect(other_user.access_tokens.count).to eq(1)
    expect(other_user.access_grants.count).to eq(1)
    expect(other_user.agent_requests.first.message).to eq("slept 7h")
  end

  it "keeps the user's Tell Daybook usage without who sent it or what they wrote" do
    destroy_account

    expect(AgentRequest.where(user_id: nil).sole).to have_attributes(provider: "anthropic",
      model: "claude-haiku-4-5", message: nil, reply: nil, transcript: nil, error: nil,
      input_tokens: 900, output_tokens: 40, cost: BigDecimal("0.0003"))
  end

  it "emails the user that the account was deleted" do
    expect { destroy_account }
      .to have_enqueued_mail(UsersMailer, :account_deleted).with("Asha Rao", "asha@example.com")
  end

  it "tells support which account was deleted, for restoring backups" do
    freeze_time do
      expect { destroy_account }.to have_enqueued_mail(UsersMailer, :account_deleted_for_support)
        .with(user.id, Time.current)
    end
  end

  it "deletes a no-email account without emailing the user" do
    no_email_user = create(:user, :no_email)

    described_class.call(user: no_email_user, password: "password")

    expect(User.exists?(no_email_user.id)).to be(false)
    expect(enqueued_jobs.map { |job| job[:args][1] }).to eq([ "account_deleted_for_support" ])
  end

  it "keeps everything when the password is wrong" do
    result = destroy_account(password: "wrong")

    expect(result.errors.full_messages_for(:current_password))
      .to eq([ "Current password is incorrect" ])
    expect(User.exists?(user.id)).to be(true)
    expect(user.entries.count).to eq(1)
    expect(user.agent_requests.first.message).to eq("slept 7h")
    expect(enqueued_jobs).to be_empty
  end

  it "keeps everything when the password is blank" do
    destroy_account(password: nil)

    expect(User.exists?(user.id)).to be(true)
  end

  it "keeps the Tell Daybook messages when deleting the user fails" do
    allow(user).to receive(:anonymise_agent_requests).and_wrap_original do |original|
      original.call
      raise ActiveRecord::RecordNotDestroyed
    end

    expect { destroy_account }.to raise_error(ActiveRecord::RecordNotDestroyed)
    expect(user.agent_requests.first.message).to eq("slept 7h")
  end
end

require "rails_helper"

RSpec.describe Habits::GettingStarted, type: :service do
  let(:user) { create(:user) }

  def getting_started
    described_class.call(user:)
  end

  def connect_app
    application = Doorkeeper::Application.create!(name: "Claude", confidential: false,
      redirect_uri: "https://claude.example.com/cb")
    OauthAccessToken.create!(application:, resource_owner_id: user.id, scopes: "mcp",
      expires_in: 1.hour, connected_at: Time.current)
  end

  it "starts with every step to do and the habits step next" do
    expect(getting_started).to eq(
      habits: :todo, entry: :todo, finance: :todo, agent: :todo, connect: :todo,
      notifications: :todo, total: 6, finished_count: 0, next_step: :habits, set_up: false,
      visible: true
    )
  end

  it "counts habits only for an active habit subscription" do
    create(:tracker_subscription, :inactive, user:)
    create(:tracker_subscription, user:, tracker: create(:tracker, :finance))

    expect(getting_started).to include(habits: :todo, finance: :done)
  end

  it "is set up once a habit is chosen and an entry is logged" do
    subscription = create(:tracker_subscription, user:, started_on: Date.current - 7)
    create(:entry, tracker_subscription: subscription)

    expect(getting_started).to include(habits: :done, entry: :done, finished_count: 2,
      next_step: :finance, set_up: true, visible: true)
  end

  it "counts only a habit entry as the first entry" do
    subscription = create(:tracker_subscription, user:, tracker: create(:tracker, :finance))
    create(:entry, tracker_subscription: subscription, data: { amount: 250 })

    expect(getting_started).to include(entry: :todo, finance: :done)
  end

  it "counts Accru AI once the user chooses an AI" do
    user.update!(ai_provider: "anthropic")

    expect(getting_started).to include(agent: :done)
  end

  it "counts notifications once reminders are on" do
    user.update!(reminders_on: true)

    expect(getting_started).to include(notifications: :done)
  end

  it "leaves the notifications step out of a no-email account" do
    result = described_class.call(user: create(:user, :no_email))

    expect(result).not_to have_key(:notifications)
    expect(result[:total]).to eq(5)
  end

  it "counts a connected AI app" do
    connect_app

    expect(getting_started).to include(connect: :done)
  end

  it "marks skipped steps and moves on to the next one" do
    user.update!(getting_started: { skipped_steps: %w[habits agent] })

    expect(getting_started).to include(habits: :skipped, agent: :skipped, finished_count: 2,
      next_step: :entry, set_up: false)
  end

  it "shows a skipped step as done once the user does it" do
    user.update!(getting_started: { skipped_steps: %w[agent] }, ai_provider: "anthropic")

    expect(getting_started).to include(agent: :done)
  end

  it "is hidden, without checking any step, once the user skips getting started" do
    user.update!(getting_started: { skipped_at: Time.current })
    allow(user).to receive(:entries)

    expect(getting_started).to eq(visible: false)
    expect(user).not_to have_received(:entries)
  end

  it "is hidden once every step is done or skipped" do
    subscription = create(:tracker_subscription, user:, started_on: Date.current - 7)
    create(:entry, tracker_subscription: subscription)
    user.update!(ai_provider: "anthropic", reminders_on: true,
      getting_started: { skipped_steps: %w[finance] })
    connect_app

    expect(getting_started).to include(finished_count: 6, next_step: nil, visible: false)
  end
end
